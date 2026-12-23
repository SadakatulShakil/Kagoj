import { z } from "zod";
import { ask } from "./ask";
import { verifyFirebaseIdToken, type FirebaseUser } from "./auth";
import { AppError, errorResponse } from "./errors";
import { intVar, type Env } from "./env";
import { ASK_PROMPT_VERSION, PROMPT_VERSION } from "./prompt";
import { createPlayApi, premiumStatus, verifyPurchase, type PlayApi } from "./premium";
import { createProvider } from "./providers";
import type { AiProvider, ReadUsage, UsageCarrier } from "./providers/types";
import { QuotaStore, type Reservation } from "./quota";
import { logRequest } from "./usage";

const BASE64 = /^[A-Za-z0-9+/]+={0,2}$/;

const ReadRequestSchema = z.object({
  task: z.literal("read_paper"),
  paperId: z.string().min(1).max(64).regex(/^[A-Za-z0-9_-]+$/),
  locale: z.enum(["bn", "en"]).catch("bn"),
  appVersion: z.string().max(32).optional(),
  images: z
    .array(
      z.object({
        mimeType: z.enum(["image/jpeg", "image/png", "image/webp"]),
        data: z.string().min(16).regex(BASE64),
      }),
    )
    .min(1),
});

export interface Deps {
  now?: () => Date;
  verify?: (authorization: string | null, projectId: string) => Promise<FirebaseUser>;
  provider?: (env: Env) => AiProvider;
  play?: (env: Env) => PlayApi;
}

export default {
  fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    return handle(request, env, ctx);
  },
} satisfies ExportedHandler<Env>;

export async function handle(request: Request, env: Env, ctx: ExecutionContext, deps: Deps = {}): Promise<Response> {
  const url = new URL(request.url);
  try {
    if (url.pathname === "/health" && request.method === "GET") {
      return Response.json({
        ok: true,
        provider: env.AI_PROVIDER || "workers-ai",
        promptVersion: PROMPT_VERSION,
        askPromptVersion: ASK_PROMPT_VERSION,
      });
    }
    if (url.pathname === "/v1/read") {
      if (request.method !== "POST") throw new AppError("bad_request", "POST only");
      return await read(request, env, ctx, deps);
    }
    // Premium works even while AI is switched off (no AI_ENABLED check).
    if (url.pathname === "/v1/premium/verify") {
      if (request.method !== "POST") throw new AppError("bad_request", "POST only");
      const user = await authenticate(request, env, deps);
      return await verifyPurchase(request, env, user, (deps.play ?? createPlayApi)(env), deps.now?.() ?? new Date());
    }
    if (url.pathname === "/v1/premium/status") {
      if (request.method !== "GET") throw new AppError("bad_request", "GET only");
      const user = await authenticate(request, env, deps);
      return await premiumStatus(env, user, deps.now?.() ?? new Date());
    }
    if (url.pathname === "/v1/ask") {
      if (request.method !== "POST") throw new AppError("bad_request", "POST only");
      const now = deps.now?.() ?? new Date();
      const user = await authorize(request, env, deps);
      return await ask(request, env, ctx, user, (deps.provider ?? createProvider)(env), now);
    }
    throw new AppError("not_found");
  } catch (e) {
    const err = e instanceof AppError ? e : new AppError("internal", "internal error", undefined, e);
    if (err.code === "internal" || err.code === "upstream_error") {
      console.error(JSON.stringify({ event: "error", code: err.code, message: err.message, cause: String(err.cause) }));
    }
    return errorResponse(err);
  }
}

function authenticate(request: Request, env: Env, deps: Deps): Promise<FirebaseUser> {
  const verify = deps.verify ?? ((a, p) => verifyFirebaseIdToken(a, p));
  return verify(request.headers.get("authorization"), env.FIREBASE_PROJECT_ID);
}

/** Auth first (callers without a token get nothing, not even validation detail), then the kill switch. */
async function authorize(request: Request, env: Env, deps: Deps): Promise<FirebaseUser> {
  const user = await authenticate(request, env, deps);
  if ((env.AI_ENABLED ?? "true").toLowerCase() === "false") {
    throw new AppError("ai_disabled", "AI is switched off");
  }
  return user;
}

async function read(request: Request, env: Env, ctx: ExecutionContext, deps: Deps): Promise<Response> {
  const now = deps.now?.() ?? new Date();
  const started = Date.now();
  const maxImageBytes = intVar(env.MAX_IMAGE_BYTES, 1_500_000);
  const maxImages = intVar(env.MAX_IMAGES, 1);

  const user = await authorize(request, env, deps);

  // Base64 is 4/3 of the bytes; allow JSON overhead on top.
  const maxBody = Math.ceil((maxImageBytes * 4) / 3) + 16_384;
  const declared = Number(request.headers.get("content-length") ?? "0");
  if (declared > maxBody) throw new AppError("too_large", "request too large");
  const bodyText = await request.text();
  if (bodyText.length > maxBody) throw new AppError("too_large", "request too large");

  let json: unknown;
  try {
    json = JSON.parse(bodyText);
  } catch {
    throw new AppError("bad_request", "body is not JSON");
  }
  const parsed = ReadRequestSchema.safeParse(json);
  if (!parsed.success) {
    throw new AppError("bad_request", `invalid ${parsed.error.issues[0]?.path.join(".") || "body"}`);
  }
  const body = parsed.data;
  if (body.images.length > maxImages) {
    throw new AppError("bad_request", `at most ${maxImages} image(s)`);
  }
  const imageBytes = body.images.reduce((n, img) => n + Math.floor((img.data.length * 3) / 4), 0);
  if (imageBytes > maxImageBytes) throw new AppError("too_large", "images too large");

  const provider = (deps.provider ?? createProvider)(env);
  const quota = new QuotaStore(env.DB);
  const limit = intVar(env.FREE_MONTHLY_QUOTA, 20);

  const base = {
    uid: user.uid,
    paperId: body.paperId,
    provider: provider.name,
    model: provider.model,
    promptVersion: PROMPT_VERSION,
    imageCount: body.images.length,
    imageBytes,
  };

  let reservation: Reservation;
  try {
    reservation = await quota.reserve(user.uid, body.paperId, limit, now, intVar(env.PREMIUM_MONTHLY_READS, 300));
  } catch (e) {
    if (e instanceof AppError) {
      ctx.waitUntil(
        logRequest(env.DB, { ...base, usage: null, latencyMs: Date.now() - started, outcome: e.code, counted: false }, now),
      );
    }
    throw e;
  }

  try {
    const out = await provider.read({
      images: body.images.map((img) => ({ base64: img.data, mimeType: img.mimeType })),
      locale: body.locale,
      maxOutputTokens: intVar(env.MAX_OUTPUT_TOKENS, 2048),
      now,
    });
    // Awaited before responding: if the client already hung up, the paper stays
    // uncounted (the app never got the result and will read it again).
    const counted = reservation.held && (await quota.confirm(user.uid, body.paperId, reservation.month, now));
    ctx.waitUntil(
      logRequest(
        env.DB,
        { ...base, model: out.model, usage: out.usage, latencyMs: Date.now() - started, outcome: "ok", counted },
        now,
      ),
    );
    return Response.json({
      result: out.result,
      model: out.model,
      provider: provider.name,
      promptVersion: PROMPT_VERSION,
      usage: { inputTokens: out.usage.inputTokens, outputTokens: out.usage.outputTokens, neurons: out.usage.neurons },
      quota: {
        month: reservation.month,
        used: reservation.used,
        limit: reservation.limit,
        premium: reservation.premium,
      },
    });
  } catch (e) {
    const err = e instanceof AppError ? e : new AppError("upstream_error", "provider failed", undefined, e);
    if (reservation.held) await quota.release(user.uid, body.paperId, reservation.month);
    const usage: ReadUsage | null = (err as AppError & UsageCarrier).usage ?? null;
    ctx.waitUntil(
      logRequest(env.DB, { ...base, usage, latencyMs: Date.now() - started, outcome: err.code, counted: false }, now),
    );
    throw err;
  }
}
