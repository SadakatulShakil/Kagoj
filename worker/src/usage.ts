import type { ReadUsage } from "./providers/types";

export interface RequestLog {
  /** Defaults to read_paper. */
  task?: "read_paper" | "ask";
  uid: string;
  paperId: string | null;
  provider: string;
  model: string | null;
  promptVersion: string;
  imageCount: number;
  imageBytes: number;
  usage: ReadUsage | null;
  latencyMs: number;
  /** "ok" or an error code. */
  outcome: string;
  counted: boolean;
}

/**
 * One structured line per request (Workers Logs / `wrangler tail`) plus a
 * row in `ai_requests` for cost-per-paper queries. Logging never fails the
 * request.
 */
export async function logRequest(db: D1Database, log: RequestLog, now: Date): Promise<void> {
  console.log(
    JSON.stringify({
      event: log.task === "ask" ? "ai_ask" : "ai_read",
      // uid prefix only: enough to spot abuse, not to identify a person.
      uid: log.uid.slice(0, 8),
      paperId: log.paperId,
      provider: log.provider,
      model: log.model,
      promptVersion: log.promptVersion,
      images: log.imageCount,
      imageBytes: log.imageBytes,
      inputTokens: log.usage?.inputTokens ?? null,
      outputTokens: log.usage?.outputTokens ?? null,
      neurons: log.usage?.neurons ?? null,
      estUsd: log.usage?.estUsd ?? null,
      latencyMs: log.latencyMs,
      outcome: log.outcome,
      counted: log.counted,
    }),
  );
  try {
    await db
      .prepare(
        `INSERT INTO ai_requests (created_at, uid, paper_id, provider, model, prompt_version, image_count,
           image_bytes, input_tokens, output_tokens, neurons, est_usd, latency_ms, outcome, counted, task)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16)`,
      )
      .bind(
        now.getTime(),
        log.uid,
        log.paperId,
        log.provider,
        log.model,
        log.promptVersion,
        log.imageCount,
        log.imageBytes,
        log.usage?.inputTokens ?? null,
        log.usage?.outputTokens ?? null,
        log.usage?.neurons ?? null,
        log.usage?.estUsd ?? null,
        log.latencyMs,
        log.outcome,
        log.counted ? 1 : 0,
        log.task ?? "read_paper",
      )
      .run();
  } catch (e) {
    console.error(JSON.stringify({ event: "log_failed", error: String(e) }));
  }
}
