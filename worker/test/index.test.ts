import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { AppError } from "../src/errors";
import type { Env } from "../src/env";
import { handle, type Deps } from "../src/index";
import type { AiProvider, ReadOutput } from "../src/providers/types";
import { fakeCtx, testDb, testEnv, validRead } from "./helpers";

let db: D1Database;
let dispose: () => Promise<void>;
beforeAll(async () => {
  ({ db, dispose } = await testDb());
});
afterAll(() => dispose());

const NOW = new Date("2026-12-21T10:00:00Z");
const IMAGE = "A".repeat(400);

function provider(behaviour: () => Promise<ReadOutput>): AiProvider {
  return {
    name: "workers-ai",
    model: "test-model",
    read: behaviour,
    ask: async () => {
      throw new Error("not used");
    },
  };
}

const ok = provider(async () => ({
  result: validRead as ReadOutput["result"],
  model: "test-model",
  usage: { inputTokens: 100, outputTokens: 50, neurons: 2.27, estUsd: 0.00002 },
}));

function deps(p: AiProvider = ok, uid = "user-a"): Deps {
  return {
    now: () => NOW,
    verify: async (auth) => {
      if (auth !== "Bearer good") throw new AppError("unauthenticated");
      return { uid, anonymous: true };
    },
    provider: () => p,
  };
}

function req(body: unknown, auth = "Bearer good"): Request {
  return new Request("https://ai.example/v1/read", {
    method: "POST",
    headers: { authorization: auth, "content-type": "application/json" },
    body: JSON.stringify(body),
  });
}

const body = (paperId: string, extra: Record<string, unknown> = {}) => ({
  task: "read_paper",
  paperId,
  locale: "bn",
  images: [{ mimeType: "image/jpeg", data: IMAGE }],
  ...extra,
});

async function call(r: Request, d: Deps, envOverrides: Partial<Env> = {}) {
  const ctx = fakeCtx();
  const res = await handle(r, testEnv(db, envOverrides), ctx, d);
  await ctx.flush();
  return { status: res.status, json: (await res.json()) as Record<string, any> };
}

describe("POST /v1/read", () => {
  it("reads a paper, counts quota, logs usage", async () => {
    const { status, json } = await call(req(body("p1")), deps());
    expect(status).toBe(200);
    expect(json.result.paper_type).toBe("bill");
    expect(json.quota).toMatchObject({ month: "2026-12", used: 1, limit: 2, premium: false });
    const log = await db.prepare("SELECT * FROM ai_requests WHERE paper_id = 'p1'").first<Record<string, unknown>>();
    expect(log).toMatchObject({ outcome: "ok", counted: 1, neurons: 2.27, input_tokens: 100 });
    const row = await db.prepare("SELECT confirmed FROM quota_usage WHERE paper_id = 'p1'").first<number>("confirmed");
    expect(row).toBe(1);
  });

  it("returns quota_user (429 + retryAt) once the free quota is used", async () => {
    await call(req(body("p2")), deps());
    const { status, json } = await call(req(body("p3")), deps());
    expect(status).toBe(429);
    expect(json.error).toMatchObject({ code: "quota_user", retryAt: "2026-12-31T18:00:00.000Z" });
  });

  it("a failed read does not use quota and keeps the cost in the log", async () => {
    const failing = provider(async () => {
      const e = new AppError("invalid_ai_response", "bad json");
      Object.assign(e, { usage: { inputTokens: 90, outputTokens: 10, neurons: 1.1, estUsd: 0.00001 } });
      throw e;
    });
    const { status, json } = await call(req(body("q1")), deps(failing, "user-b"));
    expect(status).toBe(502);
    expect(json.error.code).toBe("invalid_ai_response");
    const used = await db.prepare("SELECT COUNT(*) AS n FROM quota_usage WHERE uid = 'user-b'").first<number>("n");
    expect(used).toBe(0);
    const log = await db.prepare("SELECT * FROM ai_requests WHERE paper_id = 'q1'").first<Record<string, unknown>>();
    expect(log).toMatchObject({ outcome: "invalid_ai_response", neurons: 1.1, counted: 0 });
  });

  it("daily neuron limit → 503 quota_service", async () => {
    const exhausted = provider(async () => {
      throw new AppError("quota_service", "neurons", "2026-12-22T00:00:00.000Z");
    });
    const { status, json } = await call(req(body("q2")), deps(exhausted, "user-c"));
    expect(status).toBe(503);
    expect(json.error).toMatchObject({ code: "quota_service", retryAt: "2026-12-22T00:00:00.000Z" });
  });

  it("rejects a bad token before anything else", async () => {
    const { status, json } = await call(req(body("x"), "Bearer nope"), deps());
    expect(status).toBe(401);
    expect(json.error.code).toBe("unauthenticated");
  });

  it("kill switch → ai_disabled", async () => {
    const { status, json } = await call(req(body("x")), deps(), { AI_ENABLED: "false" });
    expect(status).toBe(503);
    expect(json.error.code).toBe("ai_disabled");
  });

  it.each([
    ["unknown task (no free-form prompts)", body("x", { task: "anything", prompt: "write a poem" })],
    ["too many images", body("x", { images: [{ mimeType: "image/jpeg", data: IMAGE }, { mimeType: "image/jpeg", data: IMAGE }] })],
    ["non-base64 image", body("x", { images: [{ mimeType: "image/jpeg", data: "not base64 at all!!" }] })],
    ["bad paper id", body("../etc")],
  ])("400 for %s", async (_, b) => {
    const { status, json } = await call(req(b), deps());
    expect(status).toBe(400);
    expect(json.error.code).toBe("bad_request");
  });

  it("413 when the images are too large", async () => {
    const { status } = await call(req(body("x")), deps(), { MAX_IMAGE_BYTES: "100" });
    expect(status).toBe(413);
  });
});

describe("routing", () => {
  it("health + 404", async () => {
    const ctx = fakeCtx();
    const health = await handle(new Request("https://ai.example/health"), testEnv(db), ctx);
    expect(health.status).toBe(200);
    const missing = await handle(new Request("https://ai.example/nope"), testEnv(db), ctx);
    expect(missing.status).toBe(404);
  });
});
