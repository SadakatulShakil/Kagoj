import { z } from "zod";
import type { FirebaseUser } from "./auth";
import { AppError } from "./errors";
import { intVar, type Env } from "./env";
import { ENTITLED_STATES, PlayClient, type PlaySubscription } from "./play";
import { ASK_QUOTA, dhakaMonth, QuotaStore, READ_QUOTA } from "./quota";

/** What the verify endpoint needs from Google (faked in tests). */
export interface PlayApi {
  subscription(purchaseToken: string): Promise<PlaySubscription>;
}

export function createPlayApi(env: Env): PlayApi {
  return new PlayClient(env.PLAY_SERVICE_ACCOUNT_JSON, env.PLAY_PACKAGE_NAME || "com.xpresolab.kagoj");
}

/** In grace period Google may report an expiry already past: keep a day. */
const GRACE_MIN_MS = 24 * 60 * 60 * 1000;

const VerifySchema = z.object({
  platform: z.enum(["android", "ios"]),
  productId: z.string().min(1).max(100),
  purchaseToken: z.string().min(1).max(4096).regex(/^[A-Za-z0-9._:-]+$/),
});

export function premiumProductIds(env: Env): string[] {
  return (env.PREMIUM_PRODUCT_IDS || "kagoj_premium_monthly,kagoj_premium_yearly")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
}

/**
 * POST /v1/premium/verify — the app sends a Play purchase (new or
 * restored). Google says whether it is real and active; premium_until
 * follows its expiry. The token now belongs to this uid (a reinstall gets a
 * new anonymous uid, so Restore must move it); the previous owner loses it.
 * Not entitled (expired, on hold, pending) is a normal 200 with
 * `premium: false`.
 */
export async function verifyPurchase(
  request: Request,
  env: Env,
  user: FirebaseUser,
  play: PlayApi,
  now: Date,
): Promise<Response> {
  let json: unknown;
  try {
    json = JSON.parse(await request.text());
  } catch {
    throw new AppError("bad_request", "body is not JSON");
  }
  const parsed = VerifySchema.safeParse(json);
  if (!parsed.success) {
    throw new AppError("bad_request", `invalid ${parsed.error.issues[0]?.path.join(".") || "body"}`);
  }
  const body = parsed.data;
  if (body.platform !== "android") {
    throw new AppError("bad_request", "only Google Play purchases are supported");
  }
  const allowed = premiumProductIds(env);
  if (!allowed.includes(body.productId)) {
    throw new AppError("bad_request", "unknown product");
  }

  const sub = await play.subscription(body.purchaseToken);
  if (!allowed.includes(sub.productId)) {
    throw new AppError("purchase_invalid", `token is for ${sub.productId}`);
  }

  const t = now.getTime();
  const entitled = ENTITLED_STATES.includes(sub.state);
  const expiryMs =
    sub.state === "SUBSCRIPTION_STATE_IN_GRACE_PERIOD"
      ? Math.max(sub.expiryMs ?? 0, t + GRACE_MIN_MS)
      : sub.expiryMs;

  const db = env.DB;
  const previousOwner = await db
    .prepare("SELECT uid FROM play_purchases WHERE purchase_token = ?1")
    .bind(body.purchaseToken)
    .first<string>("uid");

  await db
    .prepare(
      `INSERT INTO play_purchases (purchase_token, uid, product_id, state, expiry_ms, auto_renewing, linked_token, test, updated_at)
       VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)
       ON CONFLICT (purchase_token) DO UPDATE SET uid = ?2, product_id = ?3, state = ?4, expiry_ms = ?5,
         auto_renewing = ?6, linked_token = ?7, test = ?8, updated_at = ?9`,
    )
    .bind(
      body.purchaseToken,
      user.uid,
      sub.productId,
      sub.state,
      expiryMs,
      sub.autoRenewing ? 1 : 0,
      sub.linkedToken,
      sub.test ? 1 : 0,
      t,
    )
    .run();

  // A resubscribe / plan change replaces the old token: it must not count.
  const affected = new Set<string>([user.uid]);
  if (previousOwner && previousOwner !== user.uid) affected.add(previousOwner);
  if (sub.linkedToken) {
    const linkedOwner = await db
      .prepare("SELECT uid FROM play_purchases WHERE purchase_token = ?1")
      .bind(sub.linkedToken)
      .first<string>("uid");
    await db
      .prepare("UPDATE play_purchases SET state = 'REPLACED', updated_at = ?2 WHERE purchase_token = ?1")
      .bind(sub.linkedToken, t)
      .run();
    if (linkedOwner) affected.add(linkedOwner);
  }
  let premiumUntil: number | null = null;
  for (const uid of affected) {
    const until = await recomputeEntitlement(db, uid, now);
    if (uid === user.uid) premiumUntil = until;
  }

  console.log(
    JSON.stringify({
      event: "premium_verify",
      uid: user.uid.slice(0, 8),
      product: sub.productId,
      state: sub.state,
      entitled,
      test: sub.test,
      moved: previousOwner != null && previousOwner !== user.uid,
    }),
  );

  const premium = premiumUntil != null && premiumUntil > t;
  return Response.json({
    premium,
    premiumUntil: premium ? new Date(premiumUntil!).toISOString() : null,
    productId: sub.productId,
    state: sub.state,
    autoRenewing: sub.autoRenewing,
  });
}

/**
 * Sets the uid's premium_until from its Play purchases (latest entitled
 * expiry, or 0). A manual grant that lasts longer is kept. Returns it.
 */
export async function recomputeEntitlement(db: D1Database, uid: string, now: Date): Promise<number | null> {
  const states = ENTITLED_STATES.map((s) => `'${s}'`).join(", ");
  const best = await db
    .prepare(
      `SELECT product_id, expiry_ms FROM play_purchases
       WHERE uid = ?1 AND state IN (${states}) AND expiry_ms > ?2
       ORDER BY expiry_ms DESC LIMIT 1`,
    )
    .bind(uid, now.getTime())
    .first<{ product_id: string; expiry_ms: number }>();
  const until = best?.expiry_ms ?? 0;
  await db
    .prepare(
      `INSERT INTO entitlements (uid, premium_until, updated_at, product_id, source) VALUES (?1, ?2, ?3, ?4, 'play')
       ON CONFLICT (uid) DO UPDATE SET premium_until = ?2, updated_at = ?3, product_id = ?4, source = 'play'
       WHERE entitlements.source IS NOT 'manual' OR ?2 > entitlements.premium_until`,
    )
    .bind(uid, until, now.getTime(), best?.product_id ?? null)
    .run();
  const row = await db
    .prepare("SELECT premium_until FROM entitlements WHERE uid = ?1")
    .bind(uid)
    .first<number>("premium_until");
  return row && row > 0 ? row : null;
}

/** GET /v1/premium/status — plan and this month's usage, from D1. */
export async function premiumStatus(env: Env, user: FirebaseUser, now: Date): Promise<Response> {
  const db = env.DB;
  const reads = new QuotaStore(db, READ_QUOTA);
  const asks = new QuotaStore(db, ASK_QUOTA);
  const premium = await reads.isPremium(user.uid, now);
  const ent = await db
    .prepare("SELECT premium_until, product_id FROM entitlements WHERE uid = ?1")
    .bind(user.uid)
    .first<{ premium_until: number; product_id: string | null }>();
  const latest = await db
    .prepare("SELECT auto_renewing FROM play_purchases WHERE uid = ?1 ORDER BY updated_at DESC LIMIT 1")
    .bind(user.uid)
    .first<number>("auto_renewing");
  return Response.json({
    premium,
    premiumUntil: premium && ent ? new Date(ent.premium_until).toISOString() : null,
    productId: premium ? (ent?.product_id ?? null) : null,
    autoRenewing: premium ? latest === 1 : false,
    month: dhakaMonth(now),
    reads: {
      used: await reads.used(user.uid, now),
      limit: premium ? intVar(env.PREMIUM_MONTHLY_READS, 300) : intVar(env.FREE_MONTHLY_QUOTA, 20),
    },
    asks: {
      used: await asks.used(user.uid, now),
      limit: premium ? intVar(env.PREMIUM_MONTHLY_ASKS, 300) : intVar(env.FREE_MONTHLY_ASKS, 30),
    },
  });
}
