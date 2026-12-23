import type { FirebaseUser } from "./auth";
import { AppError } from "./errors";
import { intVar, type Env } from "./env";
import { ASK_PROMPT_VERSION } from "./prompt";
import type { AiProvider, ReadUsage, UsageCarrier } from "./providers/types";
import { ASK_QUOTA, QuotaStore, type Reservation } from "./quota";
import { AskRequestSchema } from "./schema";
import { logRequest } from "./usage";

/**
 * POST /v1/ask — a question about the user's own papers. Text only: the app
 * sends the question and a short summary of up to 8 matching papers (ID-like
 * values masked, prescriptions never). Its own monthly quota ([ASK_QUOTA]).
 * Called after auth and the AI_ENABLED check.
 */
export async function ask(
  request: Request,
  env: Env,
  ctx: ExecutionContext,
  user: FirebaseUser,
  provider: AiProvider,
  now: Date,
): Promise<Response> {
  const started = Date.now();
  const maxBody = intVar(env.MAX_ASK_BODY_BYTES, 16_384);
  const declared = Number(request.headers.get("content-length") ?? "0");
  if (declared > maxBody) throw new AppError("too_large", "request too large");
  const bodyText = await request.text();
  if (new TextEncoder().encode(bodyText).length > maxBody) throw new AppError("too_large", "request too large");

  let json: unknown;
  try {
    json = JSON.parse(bodyText);
  } catch {
    throw new AppError("bad_request", "body is not JSON");
  }
  const parsed = AskRequestSchema.safeParse(json);
  if (!parsed.success) {
    throw new AppError("bad_request", `invalid ${parsed.error.issues[0]?.path.join(".") || "body"}`);
  }
  const body = parsed.data;

  const quota = new QuotaStore(env.DB, ASK_QUOTA);
  const limit = intVar(env.FREE_MONTHLY_ASKS, 30);
  const base = {
    task: "ask" as const,
    uid: user.uid,
    paperId: null,
    provider: provider.name,
    model: provider.model,
    promptVersion: ASK_PROMPT_VERSION,
    imageCount: 0,
    imageBytes: 0,
  };

  let reservation: Reservation;
  try {
    reservation = await quota.reserve(user.uid, body.requestId, limit, now, intVar(env.PREMIUM_MONTHLY_ASKS, 300));
  } catch (e) {
    if (e instanceof AppError) {
      ctx.waitUntil(
        logRequest(env.DB, { ...base, usage: null, latencyMs: Date.now() - started, outcome: e.code, counted: false }, now),
      );
    }
    throw e;
  }

  try {
    const out = await provider.ask({
      request: body,
      maxOutputTokens: intVar(env.MAX_ASK_OUTPUT_TOKENS, 600),
      now,
    });
    const counted = reservation.held && (await quota.confirm(user.uid, body.requestId, reservation.month, now));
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
      promptVersion: ASK_PROMPT_VERSION,
      quota: {
        month: reservation.month,
        used: reservation.used,
        limit: reservation.limit,
        premium: reservation.premium,
      },
    });
  } catch (e) {
    const err = e instanceof AppError ? e : new AppError("upstream_error", "provider failed", undefined, e);
    if (reservation.held) await quota.release(user.uid, body.requestId, reservation.month);
    const usage: ReadUsage | null = (err as AppError & UsageCarrier).usage ?? null;
    ctx.waitUntil(
      logRequest(env.DB, { ...base, usage, latencyMs: Date.now() - started, outcome: err.code, counted: false }, now),
    );
    throw err;
  }
}
