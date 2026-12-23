import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { AppError } from "../src/errors";
import type { Env } from "../src/env";
import { handle, type Deps } from "../src/index";
import type { AiProvider, AskInput, AskOutput } from "../src/providers/types";
import { fakeCtx, testDb, testEnv } from "./helpers";

let db: D1Database;
let dispose: () => Promise<void>;
beforeAll(async () => {
  ({ db, dispose } = await testDb());
});
afterAll(() => dispose());

const NOW = new Date("2026-12-21T10:00:00Z");

function provider(behaviour: (input: AskInput) => Promise<AskOutput>): AiProvider {
  return {
    name: "workers-ai",
    model: "test-model",
    read: async () => {
      throw new Error("not used");
    },
    ask: behaviour,
  };
}

let lastInput: AskInput | undefined;
const ok = provider(async (input) => {
  lastInput = input;
  return {
    result: { answer: "২৮ ডিসেম্বর", found: true, paper_ids: ["p1"] },
    model: "test-model",
    usage: { inputTokens: 300, outputTokens: 30, neurons: 3.5, estUsd: 0.00004 },
  };
});

function deps(p: AiProvider = ok, uid = "asker"): Deps {
  return {
    now: () => NOW,
    verify: async (auth) => {
      if (auth !== "Bearer good") throw new AppError("unauthenticated");
      return { uid, anonymous: true };
    },
    provider: () => p,
  };
}

const body = (requestId: string, extra: Record<string, unknown> = {}) => ({
  task: "ask",
  requestId,
  locale: "bn",
  question: "ডেসকো বিল কবে?",
  papers: [
    {
      id: "p1",
      type: "bill",
      title: "ডেসকো বিল",
      date: "2026-11-30",
      fields: [{ label: "শেষ তারিখ", value: "2026-12-28", valueType: "date" }],
    },
  ],
  ...extra,
});

function req(b: unknown, auth = "Bearer good"): Request {
  return new Request("https://ai.example/v1/ask", {
    method: "POST",
    headers: { authorization: auth, "content-type": "application/json" },
    body: JSON.stringify(b),
  });
}

async function call(r: Request, d: Deps, env: Partial<Env> = {}) {
  const ctx = fakeCtx();
  const res = await handle(r, testEnv(db, { FREE_MONTHLY_ASKS: "2", ...env }), ctx, d);
  await ctx.flush();
  return { status: res.status, json: (await res.json()) as Record<string, any> };
}

describe("POST /v1/ask", () => {
  it("answers, counts an ask (not a paper read) and logs task=ask", async () => {
    const { status, json } = await call(req(body("q1")), deps());
    expect(status).toBe(200);
    expect(json.result).toEqual({ answer: "২৮ ডিসেম্বর", found: true, paper_ids: ["p1"] });
    expect(json.promptVersion).toBe("ask.v1");
    expect(json.quota).toMatchObject({ month: "2026-12", used: 1, limit: 2, premium: false });
    expect(lastInput?.request.papers[0]?.fields[0]?.value).toBe("2026-12-28");
    expect(lastInput?.maxOutputTokens).toBe(600);

    const ask = await db.prepare("SELECT confirmed FROM ask_usage WHERE request_id = 'q1'").first<number>("confirmed");
    expect(ask).toBe(1);
    const reads = await db.prepare("SELECT COUNT(*) AS n FROM quota_usage WHERE uid = 'asker'").first<number>("n");
    expect(reads).toBe(0);
    const log = await db
      .prepare("SELECT task, outcome, counted, paper_id, image_count FROM ai_requests WHERE uid = 'asker'")
      .first<Record<string, unknown>>();
    expect(log).toMatchObject({ task: "ask", outcome: "ok", counted: 1, paper_id: null, image_count: 0 });
  });

  it("a retry with the same requestId is free; the limit returns quota_user", async () => {
    await call(req(body("q1")), deps()); // retry of q1
    const second = await call(req(body("q2")), deps());
    expect(second.json.quota.used).toBe(2);
    const third = await call(req(body("q3")), deps());
    expect(third.status).toBe(429);
    expect(third.json.error).toMatchObject({ code: "quota_user", retryAt: "2026-12-31T18:00:00.000Z" });
  });

  it("a failed answer releases the slot", async () => {
    const failing = provider(async () => {
      throw new AppError("invalid_ai_response", "bad");
    });
    const { status } = await call(req(body("f1")), deps(failing, "unlucky"));
    expect(status).toBe(502);
    const n = await db.prepare("SELECT COUNT(*) AS n FROM ask_usage WHERE uid = 'unlucky'").first<number>("n");
    expect(n).toBe(0);
  });

  it("validates: no token, empty question, too many papers, images, body size", async () => {
    expect((await call(req(body("v1"), "Bearer bad"), deps())).status).toBe(401);
    expect((await call(req(body("v2", { question: "  " })), deps())).json.error.code).toBe("bad_request");
    const many = Array.from({ length: 9 }, (_, i) => ({ id: `p${i}`, type: "bill", title: "x", fields: [] }));
    expect((await call(req(body("v3", { papers: many })), deps())).json.error.code).toBe("bad_request");
    const big = await call(req(body("v4", { question: "x".repeat(400) })), deps(), { MAX_ASK_BODY_BYTES: "300" });
    expect(big.status).toBe(413);
    expect((await call(req(body("v5", { task: "read_paper" })), deps())).json.error.code).toBe("bad_request");
  });

  it("AI_ENABLED=false → ai_disabled", async () => {
    const { status, json } = await call(req(body("d1")), deps(), { AI_ENABLED: "false" });
    expect(status).toBe(503);
    expect(json.error.code).toBe("ai_disabled");
  });

  it("premium users are not limited", async () => {
    await db
      .prepare("INSERT INTO entitlements (uid, premium_until, updated_at) VALUES ('rich', ?1, ?1)")
      .bind(NOW.getTime() + 86_400_000)
      .run();
    for (const id of ["a", "b", "c"]) {
      expect((await call(req(body(id)), deps(ok, "rich"))).status).toBe(200);
    }
  });
});
