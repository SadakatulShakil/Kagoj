/**
 * Error contract with the app. The app maps `error.code` to its
 * AppException types (lib/core/ai/worker_ai_provider.dart) — keep both in sync.
 */
export const ERROR_STATUS = {
  bad_request: 400,
  unauthenticated: 401,
  not_found: 404,
  too_large: 413,
  safety_blocked: 422,
  quota_user: 429,
  purchase_invalid: 402,
  invalid_ai_response: 502,
  quota_service: 503,
  ai_disabled: 503,
  upstream_error: 502,
  internal: 500,
} as const;

export type ErrorCode = keyof typeof ERROR_STATUS;

export class AppError extends Error {
  constructor(
    readonly code: ErrorCode,
    message: string = code,
    /** When the client may retry, as an ISO timestamp (quota errors). */
    readonly retryAt?: string,
    override readonly cause?: unknown,
  ) {
    super(message);
    this.name = "AppError";
  }

  get status(): number {
    return ERROR_STATUS[this.code];
  }
}

export function errorResponse(err: AppError): Response {
  const body: Record<string, unknown> = { code: err.code, message: err.message };
  if (err.retryAt) body.retryAt = err.retryAt;
  return Response.json({ error: body }, { status: err.status });
}

/** Next 00:00 UTC — when the Workers AI daily free allocation resets. */
export function nextUtcMidnight(now: Date): string {
  const d = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1));
  return d.toISOString();
}
