import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { AppError } from "../src/errors";
import type { Env } from "../src/env";
import { handle, type Deps } from "../src/index";
import type { PlaySubscription } from "../src/play";
import type { PlayApi } from "../src/premium";
import type { AiProvider, ReadOutput } from "../src/providers/types";
import { fakeCtx, testDb, testEnv, validRead } from "./helpers";

let db: D1Database;
let dispose: () => Promise<void>;
beforeAll(async () => {
  ({ db, dispose } = await testDb());
});
afterAll(() => dispose());

const NOW = new Date("2026-12-21T10:00:00Z");
const DAY = 86_400_000;

/** Google's view of each token. */
const google = new Map<string, PlaySubscription | "invalid">();
const play: PlayApi = {
  async subscription(token) {
    const s = google.get(token);
    if (s == null || s === "invalid") throw new AppError("purchase_invalid", "unknown token");
    return s;
  },
};

const sub = (over: Partial<PlaySubscription> = {}): PlaySubscription => ({
  state: "SUBSCRIPTION_STATE_ACTIVE",
  productId: "kagoj_premium_monthly",
  expiryMs: NOW.getTime() + 30 * DAY,
  autoRenewing: true,
  linkedToken: null,
  test: true,
  ...over,
});

const reader: AiProvider = {
  name: "workers-ai",
  model: "m",
  read: async () => ({
    result: validRead as ReadOutput["result"],
    model: "m",
    usage: { inputTokens: 1, outputTokens: 1, neurons: 1, estUsd: 0 },
  }),
  ask: async () => {
    throw new Error("unused");
  },
};

function deps(uid: string): Deps {
  return {
    now: () => NOW,
    verify: async (auth) => {
      if (auth !== "Bearer good") throw new AppError("unauthenticated");
      return { uid, anonymous: true };
    },
    play: () => play,
    provider: () => reader,
  };
}

async function call(uid: string, path: string, body?: unknown, env: Partial<Env> = {}) {
  const ctx = fakeCtx();
  const res = await handle(
    new Request(`https://ai.example${path}`, {
      method: body === undefined ? "GET" : "POST",
      headers: { authorization: "Bearer good", "content-type": "application/json" },
      body: body === undefined ? undefined : JSON.stringify(body),
    }),
    testEnv(db, { FREE_MONTHLY_QUOTA: "2", PREMIUM_MONTHLY_READS: "3", ...env }),
    ctx,
    deps(uid),
  );
  await ctx.flush();
  return { status: res.status, json: (await res.json()) as Record<string, any> };
}

const verify = (uid: string, token: string, productId = "kagoj_premium_monthly", extra: Record<string, unknown> = {}) =>
  call(uid, "/v1/premium/verify", { platform: "android", productId, purchaseToken: token, ...extra });

const read = (uid: string, paperId: string) =>
  call(uid, "/v1/read", { task: "read_paper", paperId, locale: "bn", images: [{ mimeType: "image/jpeg", data: "A".repeat(400) }] });

describe("POST /v1/premium/verify", () => {
  it("an active purchase makes the user premium until its expiry", async () => {
    google.set("tok-a", sub());
    const { status, json } = await verify("buyer", "tok-a");
    expect(status).toBe(200);
    expect(json).toMatchObject({
      premium: true,
      premiumUntil: new Date(NOW.getTime() + 30 * DAY).toISOString(),
      productId: "kagoj_premium_monthly",
      autoRenewing: true,
    });
    const ent = await db.prepare("SELECT premium_until, source FROM entitlements WHERE uid = 'buyer'").first();
    expect(ent).toMatchObject({ premium_until: NOW.getTime() + 30 * DAY, source: "play" });
  });

  it("premium lifts the free limit up to the fair-use cap", async () => {
    for (const p of ["r1", "r2", "r3"]) expect((await read("buyer", p)).status).toBe(200);
    const over = await read("buyer", "r4");
    expect(over.status).toBe(429);
    expect(over.json.error.code).toBe("quota_user");
    const free = ["f1", "f2", "f3"];
    const statuses = [];
    for (const p of free) statuses.push((await read("freebie", p)).status);
    expect(statuses).toEqual([200, 200, 429]);
  });

  it("cancelled but paid-up still counts; expired / on hold / pending do not", async () => {
    google.set("tok-c", sub({ state: "SUBSCRIPTION_STATE_CANCELED", autoRenewing: false }));
    expect((await verify("canceller", "tok-c")).json.premium).toBe(true);

    for (const [i, state] of (
      ["SUBSCRIPTION_STATE_EXPIRED", "SUBSCRIPTION_STATE_ON_HOLD", "SUBSCRIPTION_STATE_PENDING"] as const
    ).entries()) {
      google.set(`tok-x${i}`, sub({ state }));
      const r = await verify(`lapsed${i}`, `tok-x${i}`);
      expect(r.status).toBe(200);
      expect(r.json).toMatchObject({ premium: false, premiumUntil: null, state });
    }
  });

  it("grace period keeps premium at least a day even if Google's expiry passed", async () => {
    google.set("tok-g", sub({ state: "SUBSCRIPTION_STATE_IN_GRACE_PERIOD", expiryMs: NOW.getTime() - 1000 }));
    const { json } = await verify("grace", "tok-g");
    expect(json.premium).toBe(true);
    expect(Date.parse(json.premiumUntil)).toBe(NOW.getTime() + DAY);
  });

  it("restore on a new install moves premium to the new uid", async () => {
    google.set("tok-m", sub({ productId: "kagoj_premium_yearly", expiryMs: NOW.getTime() + 365 * DAY }));
    expect((await verify("phone-old", "tok-m", "kagoj_premium_yearly")).json.premium).toBe(true);
    expect((await verify("phone-new", "tok-m", "kagoj_premium_yearly")).json.premium).toBe(true);
    expect((await call("phone-old", "/v1/premium/status")).json.premium).toBe(false);
    expect((await call("phone-new", "/v1/premium/status")).json.premium).toBe(true);
  });

  it("a replacing purchase retires its linked token", async () => {
    google.set("tok-old", sub({ expiryMs: NOW.getTime() + 5 * DAY }));
    await verify("switcher", "tok-old");
    google.set("tok-new", sub({ productId: "kagoj_premium_yearly", linkedToken: "tok-old", expiryMs: NOW.getTime() + 365 * DAY }));
    const { json } = await verify("switcher", "tok-new", "kagoj_premium_yearly");
    expect(json.productId).toBe("kagoj_premium_yearly");
    const old = await db.prepare("SELECT state FROM play_purchases WHERE purchase_token = 'tok-old'").first<string>("state");
    expect(old).toBe("REPLACED");
  });

  it("a manual grant that lasts longer survives a shorter Play purchase", async () => {
    const far = NOW.getTime() + 1000 * DAY;
    await db
      .prepare("INSERT INTO entitlements (uid, premium_until, updated_at, source) VALUES ('vip', ?1, ?2, 'manual')")
      .bind(far, NOW.getTime())
      .run();
    google.set("tok-v", sub());
    const { json } = await verify("vip", "tok-v");
    expect(Date.parse(json.premiumUntil)).toBe(far);
  });

  it("rejects: unknown token (402), wrong product, iOS, bad body, no auth", async () => {
    google.set("tok-bad", "invalid");
    const bad = await verify("u", "tok-bad");
    expect(bad.status).toBe(402);
    expect(bad.json.error.code).toBe("purchase_invalid");
    expect((await verify("u", "tok-a", "some_other_product")).json.error.code).toBe("bad_request");
    google.set("tok-foreign", sub({ productId: "not_ours" }));
    expect((await verify("u", "tok-foreign")).json.error.code).toBe("purchase_invalid");
    expect((await verify("u", "tok-a", "kagoj_premium_monthly", { platform: "ios" })).json.error.code).toBe("bad_request");
    expect((await verify("u", "has spaces")).json.error.code).toBe("bad_request");
  });

  it("works while AI is switched off", async () => {
    google.set("tok-off", sub());
    expect((await verify("offline-ai", "tok-off", "kagoj_premium_monthly", {}).then((r) => r)).status).toBe(200);
    const off = await call("offline-ai", "/v1/premium/status", undefined, { AI_ENABLED: "false" });
    expect(off.status).toBe(200);
  });
});

describe("GET /v1/premium/status", () => {
  it("free user: plan and this month's usage", async () => {
    const { status, json } = await call("freebie", "/v1/premium/status", undefined, { FREE_MONTHLY_ASKS: "30" });
    expect(status).toBe(200);
    expect(json).toMatchObject({
      premium: false,
      premiumUntil: null,
      month: "2026-12",
      reads: { used: 2, limit: 2 },
      asks: { used: 0, limit: 30 },
    });
  });

  it("premium user: fair-use limits", async () => {
    const { json } = await call("buyer", "/v1/premium/status", undefined, { PREMIUM_MONTHLY_ASKS: "300" });
    expect(json).toMatchObject({ premium: true, productId: "kagoj_premium_monthly", autoRenewing: true });
    expect(json.reads).toEqual({ used: 3, limit: 3 });
    expect(json.asks.limit).toBe(300);
  });
});
