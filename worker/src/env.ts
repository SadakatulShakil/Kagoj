export interface Env {
  AI: Ai;
  DB: D1Database;

  AI_PROVIDER?: string;
  AI_ENABLED?: string;
  FIREBASE_PROJECT_ID: string;
  FREE_MONTHLY_QUOTA?: string;
  MAX_IMAGE_BYTES?: string;
  MAX_IMAGES?: string;
  MAX_OUTPUT_TOKENS?: string;
  FREE_MONTHLY_ASKS?: string;
  PREMIUM_MONTHLY_READS?: string;
  PREMIUM_MONTHLY_ASKS?: string;
  PLAY_PACKAGE_NAME?: string;
  /** Comma-separated subscription product ids that grant premium. */
  PREMIUM_PRODUCT_IDS?: string;
  /** Wrangler secret: the Play service account's JSON key. */
  PLAY_SERVICE_ACCOUNT_JSON?: string;
  MAX_ASK_BODY_BYTES?: string;
  MAX_ASK_OUTPUT_TOKENS?: string;

  WORKERS_AI_MODEL?: string;
  NEURONS_PER_M_INPUT?: string;
  NEURONS_PER_M_OUTPUT?: string;
  USD_PER_K_NEURONS?: string;

  CLAUDE_MODEL?: string;
  CLAUDE_USD_PER_M_INPUT?: string;
  CLAUDE_USD_PER_M_OUTPUT?: string;
  ANTHROPIC_API_KEY?: string;
}

export function intVar(value: string | undefined, fallback: number): number {
  const n = Number.parseInt(value ?? "", 10);
  return Number.isFinite(n) ? n : fallback;
}

export function numVar(value: string | undefined, fallback: number): number {
  const n = Number.parseFloat(value ?? "");
  return Number.isFinite(n) ? n : fallback;
}
