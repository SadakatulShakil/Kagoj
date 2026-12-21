import Anthropic from "@anthropic-ai/sdk";
import { AppError } from "../errors";
import { numVar, type Env } from "../env";
import { SYSTEM_PROMPT, userPrompt } from "../prompt";
import { extractJsonObject, PAPER_READ_JSON_SCHEMA, parsePaperRead } from "../schema";
import type { AiProvider, ReadInput, ReadOutput, ReadUsage, UsageCarrier } from "./types";

export const DEFAULT_CLAUDE_MODEL = "claude-haiku-5-5";

/** Thinking tokens count against max_tokens; keep room for them. */
const MIN_CLAUDE_MAX_TOKENS = 4096;

type MessagesCreate = (body: Anthropic.MessageCreateParamsNonStreaming) => Promise<Anthropic.Message>;

export class ClaudeProvider implements AiProvider {
  readonly name = "claude" as const;
  readonly model: string;
  private readonly usdPerMInput: number;
  private readonly usdPerMOutput: number;
  private readonly create: MessagesCreate;

  constructor(env: Env, create?: MessagesCreate) {
    this.model = env.CLAUDE_MODEL || DEFAULT_CLAUDE_MODEL;
    this.usdPerMInput = numVar(env.CLAUDE_USD_PER_M_INPUT, 0.1);
    this.usdPerMOutput = numVar(env.CLAUDE_USD_PER_M_OUTPUT, 0.5);
    if (create) {
      this.create = create;
    } else {
      if (!env.ANTHROPIC_API_KEY) {
        throw new AppError("upstream_error", "ANTHROPIC_API_KEY secret is not set");
      }
      // Short timeout + one retry: the app has its own backoff queue.
      const client = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY, timeout: 60_000, maxRetries: 1 });
      this.create = (body) => client.messages.create(body);
    }
  }

  async read(input: ReadInput): Promise<ReadOutput> {
    const content: Anthropic.ContentBlockParam[] = input.images.map((img) => ({
      type: "image",
      source: { type: "base64", media_type: img.mimeType, data: img.base64 },
    }));
    content.push({ type: "text", text: userPrompt(input.locale, input.images.length, input.now) });

    let message: Anthropic.Message;
    try {
      message = await this.create({
        model: this.model,
        max_tokens: Math.max(input.maxOutputTokens, MIN_CLAUDE_MAX_TOKENS),
        system: SYSTEM_PROMPT,
        messages: [{ role: "user", content }],
        // Extraction is routine work: low effort keeps thinking (and cost) small.
        output_config: {
          effort: "low",
          format: { type: "json_schema", schema: PAPER_READ_JSON_SCHEMA as unknown as Record<string, unknown> },
        },
      });
    } catch (e) {
      throw mapClaudeError(e);
    }

    const usage = this.usageOf(message.usage);
    try {
      if (message.stop_reason === "refusal") {
        throw new AppError("safety_blocked", `refusal: ${message.stop_details?.category ?? "unknown"}`);
      }
      if (message.stop_reason === "max_tokens") {
        throw new AppError("invalid_ai_response", "output truncated at max_tokens");
      }
      const text = message.content
        .filter((b): b is Anthropic.TextBlock => b.type === "text")
        .map((b) => b.text)
        .join("");
      return { result: parsePaperRead(extractJsonObject(text)), model: message.model, usage };
    } catch (e) {
      const err = e instanceof AppError ? e : new AppError("invalid_ai_response", "unreadable output", undefined, e);
      (err as AppError & UsageCarrier).usage = usage;
      throw err;
    }
  }

  private usageOf(u: Anthropic.Usage): ReadUsage {
    const inputTokens =
      u.input_tokens + (u.cache_creation_input_tokens ?? 0) + (u.cache_read_input_tokens ?? 0);
    const outputTokens = u.output_tokens;
    const estUsd = (inputTokens * this.usdPerMInput + outputTokens * this.usdPerMOutput) / 1_000_000;
    return { inputTokens, outputTokens, neurons: null, estUsd: Math.round(estUsd * 1e8) / 1e8 };
  }
}

/** Typed SDK errors → our codes (most specific first). */
export function mapClaudeError(e: unknown): AppError {
  if (e instanceof AppError) return e;
  if (e instanceof Anthropic.RateLimitError) {
    return new AppError("quota_service", "claude rate limit", undefined, e);
  }
  if (e instanceof Anthropic.AuthenticationError || e instanceof Anthropic.PermissionDeniedError) {
    return new AppError("upstream_error", "claude credentials rejected", undefined, e);
  }
  if (e instanceof Anthropic.BadRequestError) {
    return new AppError("upstream_error", `claude bad request: ${e.message.slice(0, 200)}`, undefined, e);
  }
  if (e instanceof Anthropic.APIError && e.status === 529) {
    return new AppError("quota_service", "claude overloaded", undefined, e);
  }
  if (e instanceof Anthropic.APIConnectionError) {
    return new AppError("upstream_error", "claude connection", undefined, e);
  }
  if (e instanceof Anthropic.APIError) {
    return new AppError("upstream_error", `claude ${e.status ?? "?"}`, undefined, e);
  }
  return new AppError("upstream_error", "claude unknown error", undefined, e);
}
