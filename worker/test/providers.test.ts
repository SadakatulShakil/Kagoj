import Anthropic from "@anthropic-ai/sdk";
import { describe, expect, it } from "vitest";
import type { AppError } from "../src/errors";
import { ClaudeProvider, mapClaudeError } from "../src/providers/claude";
import { createProvider } from "../src/providers";
import type { ReadInput, UsageCarrier } from "../src/providers/types";
import { mapWorkersAiError, WorkersAiProvider } from "../src/providers/workers-ai";
import { testEnv, validRead } from "./helpers";

const NOW = new Date("2026-12-21T10:00:00Z");
const input: ReadInput = {
  images: [{ base64: "AAAA", mimeType: "image/jpeg" }],
  locale: "bn",
  maxOutputTokens: 2048,
  now: NOW,
};
const env = testEnv({} as D1Database);

async function rejection(p: Promise<unknown>): Promise<AppError & UsageCarrier> {
  try {
    await p;
  } catch (e) {
    return e as AppError & UsageCarrier;
  }
  throw new Error("expected rejection");
}

describe("WorkersAiProvider", () => {
  it("sends image + prompt and computes neurons from usage", async () => {
    let sent: Record<string, unknown> = {};
    const p = new WorkersAiProvider(env, async (_model, inputs) => {
      sent = inputs;
      return {
        choices: [{ message: { content: "```json\n" + JSON.stringify(validRead) + "\n```" } }],
        usage: { prompt_tokens: 1000, completion_tokens: 200 },
      };
    });
    const out = await p.read(input);
    expect(out.result.paper_type).toBe("bill");
    expect(out.model).toBe("@cf/google/gemma-4-26b-a4b-it");
    // 1000 × 9091/1M + 200 × 27273/1M = 9.091 + 5.4546
    expect(out.usage.neurons).toBeCloseTo(14.546, 3);
    expect(out.usage.estUsd).toBeCloseTo(0.00016, 5);
    const user = (sent.messages as { content: { type: string; image_url?: { url: string } }[] }[])[1]!;
    expect(user.content[0]!.image_url!.url).toBe("data:image/jpeg;base64,AAAA");
    expect(sent.chat_template_kwargs).toEqual({ enable_thinking: false });
  });

  it("accepts the legacy { response } shape", async () => {
    const p = new WorkersAiProvider(env, async () => ({ response: JSON.stringify(validRead) }));
    expect((await p.read(input)).result.title).toBe(validRead.title);
  });

  it("keeps usage on an invalid output so cost is still logged", async () => {
    const p = new WorkersAiProvider(env, async () => ({
      choices: [{ message: { content: "I cannot read this" } }],
      usage: { prompt_tokens: 10, completion_tokens: 5 },
    }));
    const err = await rejection(p.read(input));
    expect(err.code).toBe("invalid_ai_response");
    expect(err.usage?.inputTokens).toBe(10);
  });

  it("maps the daily free neuron limit to quota_service with retryAt", () => {
    const err = mapWorkersAiError(
      new Error("4006: you have used up your daily free allocation of 10,000 neurons, please upgrade"),
      NOW,
    );
    expect(err.code).toBe("quota_service");
    expect(err.retryAt).toBe("2026-12-22T00:00:00.000Z");
    expect(mapWorkersAiError(new Error("3040: Capacity temporarily exceeded"), NOW).code).toBe("quota_service");
    expect(mapWorkersAiError(new Error("boom"), NOW).code).toBe("upstream_error");
  });

  it("content filter → safety_blocked", async () => {
    const p = new WorkersAiProvider(env, async () => ({
      choices: [{ message: { content: "" }, finish_reason: "content_filter" }],
    }));
    expect((await rejection(p.read(input))).code).toBe("safety_blocked");
  });
});

function claudeMessage(overrides: Partial<Anthropic.Message> = {}): Anthropic.Message {
  return {
    id: "msg_1",
    type: "message",
    role: "assistant",
    model: "claude-haiku-5-5",
    content: [{ type: "text", text: JSON.stringify(validRead), citations: null }],
    stop_reason: "end_turn",
    stop_sequence: null,
    usage: { input_tokens: 1500, output_tokens: 300 },
    ...overrides,
  } as Anthropic.Message;
}

describe("ClaudeProvider", () => {
  it("requests structured output at low effort and parses the reply", async () => {
    let body: Anthropic.MessageCreateParamsNonStreaming | undefined;
    const p = new ClaudeProvider(env, async (b) => {
      body = b;
      return claudeMessage();
    });
    const out = await p.read(input);
    expect(out.result).toEqual(validRead);
    expect(body?.model).toBe("claude-haiku-5-5");
    expect(body?.output_config?.effort).toBe("low");
    expect(body?.output_config?.format?.type).toBe("json_schema");
    // (1500 × 0.10 + 300 × 0.50) / 1M
    expect(out.usage.estUsd).toBeCloseTo(0.0003, 7);
  });

  it("refusal → safety_blocked, with usage", async () => {
    const p = new ClaudeProvider(env, async () =>
      claudeMessage({ stop_reason: "refusal", content: [] } as Partial<Anthropic.Message>),
    );
    const err = await rejection(p.read(input));
    expect(err.code).toBe("safety_blocked");
    expect(err.usage?.outputTokens).toBe(300);
  });

  it("maps SDK errors", () => {
    const headers = new Headers();
    expect(mapClaudeError(new Anthropic.RateLimitError(429, undefined, "slow down", headers)).code).toBe(
      "quota_service",
    );
    expect(mapClaudeError(new Anthropic.AuthenticationError(401, undefined, "bad key", headers)).code).toBe(
      "upstream_error",
    );
    expect(mapClaudeError(new Anthropic.APIError(529, undefined, "overloaded", headers)).code).toBe("quota_service");
  });

  it("without the secret, claude provider refuses to start", () => {
    expect(() => createProvider({ ...env, AI_PROVIDER: "claude" })).toThrow(/ANTHROPIC_API_KEY/);
  });
});

describe("createProvider", () => {
  it("defaults to workers-ai", () => {
    expect(createProvider(env).name).toBe("workers-ai");
    expect(createProvider({ ...env, AI_PROVIDER: "claude", ANTHROPIC_API_KEY: "sk-test" }).name).toBe("claude");
  });
});
