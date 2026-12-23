import { AppError, nextUtcMidnight } from "../errors";
import { numVar, type Env } from "../env";
import { ASK_SYSTEM_PROMPT, askUserPrompt, SYSTEM_PROMPT, userPrompt } from "../prompt";
import { extractJsonObject, parseAskResult, parsePaperRead } from "../schema";
import type { AiProvider, AskInput, AskOutput, ReadInput, ReadOutput, ReadUsage, UsageCarrier } from "./types";

export const DEFAULT_WORKERS_AI_MODEL = "@cf/google/gemma-4-26b-a4b-it";

/** Subset of the Workers AI text-generation response we read. */
interface WorkersAiResponse {
  response?: unknown;
  choices?: { message?: { content?: unknown }; finish_reason?: string }[];
  usage?: { prompt_tokens?: number; completion_tokens?: number };
}

type RunFn = (model: string, inputs: Record<string, unknown>) => Promise<unknown>;

export class WorkersAiProvider implements AiProvider {
  readonly name = "workers-ai" as const;
  readonly model: string;
  private readonly neuronsPerMInput: number;
  private readonly neuronsPerMOutput: number;
  private readonly usdPerKNeurons: number;
  private readonly run: RunFn;

  constructor(env: Env, run?: RunFn) {
    this.model = env.WORKERS_AI_MODEL || DEFAULT_WORKERS_AI_MODEL;
    this.neuronsPerMInput = numVar(env.NEURONS_PER_M_INPUT, 9091);
    this.neuronsPerMOutput = numVar(env.NEURONS_PER_M_OUTPUT, 27273);
    this.usdPerKNeurons = numVar(env.USD_PER_K_NEURONS, 0.011);
    this.run = run ?? ((model, inputs) => env.AI.run(model as Parameters<Ai["run"]>[0], inputs as never));
  }

  async read(input: ReadInput): Promise<ReadOutput> {
    const content: Record<string, unknown>[] = input.images.map((img) => ({
      type: "image_url",
      image_url: { url: `data:${img.mimeType};base64,${img.base64}` },
    }));
    content.push({ type: "text", text: userPrompt(input.locale, input.images.length, input.now) });
    const { value, usage } = await this.generate(SYSTEM_PROMPT, content, input.maxOutputTokens, input.now, (text) =>
      parsePaperRead(extractJsonObject(text)),
    );
    return { result: value, model: this.model, usage };
  }

  async ask(input: AskInput): Promise<AskOutput> {
    const sent = new Set(input.request.papers.map((p) => p.id));
    const { value, usage } = await this.generate(
      ASK_SYSTEM_PROMPT,
      askUserPrompt(input.request, input.now),
      input.maxOutputTokens,
      input.now,
      (text) => parseAskResult(extractJsonObject(text), sent),
    );
    return { result: value, model: this.model, usage };
  }

  /** One chat completion; [parse] errors carry the usage so cost is logged. */
  private async generate<T>(
    system: string,
    content: string | Record<string, unknown>[],
    maxOutputTokens: number,
    now: Date,
    parse: (text: string) => T,
  ): Promise<{ value: T; usage: ReadUsage }> {
    let raw: WorkersAiResponse;
    try {
      raw = (await this.run(this.model, {
        messages: [
          { role: "system", content: system },
          { role: "user", content },
        ],
        max_tokens: maxOutputTokens,
        max_completion_tokens: maxOutputTokens,
        temperature: 0,
        // Gemma 4 reasons by default and spent the whole output budget on it
        // (finish_reason "length", JSON cut off). These tasks need no reasoning.
        chat_template_kwargs: { enable_thinking: false },
      })) as WorkersAiResponse;
    } catch (e) {
      throw mapWorkersAiError(e, now);
    }

    const usage = this.usageOf(raw);
    try {
      return { value: parse(textOf(raw)), usage };
    } catch (e) {
      const err = e instanceof AppError ? e : new AppError("invalid_ai_response", "unreadable output", undefined, e);
      (err as AppError & UsageCarrier).usage = usage;
      throw err;
    }
  }

  /** Neurons from token counts × the model's published rates. */
  usageOf(raw: WorkersAiResponse): ReadUsage {
    const inputTokens = raw.usage?.prompt_tokens ?? null;
    const outputTokens = raw.usage?.completion_tokens ?? null;
    if (inputTokens == null || outputTokens == null) {
      return { inputTokens, outputTokens, neurons: null, estUsd: null };
    }
    const neurons =
      (inputTokens * this.neuronsPerMInput) / 1_000_000 + (outputTokens * this.neuronsPerMOutput) / 1_000_000;
    return {
      inputTokens,
      outputTokens,
      neurons: round(neurons, 3),
      // Price if billed (above the 10k/day free allocation).
      estUsd: round((neurons / 1000) * this.usdPerKNeurons, 8),
    };
  }
}

function textOf(raw: WorkersAiResponse): string {
  const choice = raw.choices?.[0];
  if (choice?.finish_reason === "content_filter") {
    throw new AppError("safety_blocked", "content filtered");
  }
  const text = choice?.message?.content ?? raw.response;
  if (typeof text === "string") return text;
  // Some models already return parsed JSON.
  if (text && typeof text === "object") return JSON.stringify(text);
  throw new AppError("invalid_ai_response", "empty output");
}

/**
 * Workers AI errors arrive as thrown Errors whose message carries the
 * Cloudflare error code, e.g. "4006: you have used up your daily free
 * allocation of 10,000 neurons…" or "3040: Capacity temporarily exceeded".
 */
export function mapWorkersAiError(e: unknown, now: Date): AppError {
  const message = e instanceof Error ? e.message : String(e);
  if (/\b4006\b|daily free allocation|neurons/i.test(message)) {
    return new AppError("quota_service", "workers-ai daily neuron allocation used", nextUtcMidnight(now), e);
  }
  if (/\b3040\b|\b429\b|capacity|rate limit|too many requests/i.test(message)) {
    return new AppError("quota_service", "workers-ai capacity / rate limit", undefined, e);
  }
  if (/JSON Mode couldn't be met/i.test(message)) {
    return new AppError("invalid_ai_response", "json mode not met", undefined, e);
  }
  if (/safety|content policy|flagged/i.test(message)) {
    return new AppError("safety_blocked", "workers-ai safety", undefined, e);
  }
  return new AppError("upstream_error", `workers-ai: ${message.slice(0, 200)}`, undefined, e);
}

function round(n: number, digits: number): number {
  const f = 10 ** digits;
  return Math.round(n * f) / f;
}
