import { AppError } from "./errors";

/** Bangladesh is UTC+6 all year (no DST). */
const DHAKA_OFFSET_MS = 6 * 60 * 60 * 1000;

/** `yyyy-MM` of [now] in Asia/Dhaka. */
export function dhakaMonth(now: Date): string {
  const d = new Date(now.getTime() + DHAKA_OFFSET_MS);
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
}

/** 00:00 on the 1st of next month in Asia/Dhaka, as an ISO UTC timestamp. */
export function nextDhakaMonthStart(now: Date): string {
  const d = new Date(now.getTime() + DHAKA_OFFSET_MS);
  const startUtc = Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 1) - DHAKA_OFFSET_MS;
  return new Date(startUtc).toISOString();
}

export interface Reservation {
  /** True when this request took a new slot (and must release it on failure). */
  isNew: boolean;
  premium: boolean;
  month: string;
  used: number;
  limit: number;
}

/**
 * Monthly free quota per uid, kept in D1.
 *
 * A slot is reserved atomically *before* the model runs (one INSERT that
 * only succeeds while the count is under the limit), and released if the
 * read fails — so concurrent requests can't overshoot and failures are free.
 * Re-reading a paper already counted this month is free.
 */
export class QuotaStore {
  constructor(private readonly db: D1Database) {}

  async isPremium(uid: string, now: Date): Promise<boolean> {
    const row = await this.db
      .prepare("SELECT premium_until FROM entitlements WHERE uid = ?1")
      .bind(uid)
      .first<{ premium_until: number }>();
    return row != null && row.premium_until > now.getTime();
  }

  async reserve(uid: string, paperId: string, limit: number, now: Date): Promise<Reservation> {
    const month = dhakaMonth(now);
    const premium = await this.isPremium(uid, now);
    const cap = premium ? Number.MAX_SAFE_INTEGER : limit;

    const insert = await this.db
      .prepare(
        `INSERT OR IGNORE INTO quota_usage (uid, month, paper_id, created_at)
         SELECT ?1, ?2, ?3, ?4
         WHERE (SELECT COUNT(*) FROM quota_usage WHERE uid = ?1 AND month = ?2) < ?5`,
      )
      .bind(uid, month, paperId, now.getTime(), cap)
      .run();
    const isNew = (insert.meta.changes ?? 0) > 0;

    const used =
      (await this.db
        .prepare("SELECT COUNT(*) AS n FROM quota_usage WHERE uid = ?1 AND month = ?2")
        .bind(uid, month)
        .first<number>("n")) ?? 0;

    if (!isNew) {
      const already = await this.db
        .prepare("SELECT 1 AS x FROM quota_usage WHERE uid = ?1 AND month = ?2 AND paper_id = ?3")
        .bind(uid, month, paperId)
        .first<number>("x");
      if (already == null) {
        throw new AppError("quota_user", `free quota ${limit} used for ${month}`, nextDhakaMonthStart(now));
      }
    }
    return { isNew, premium, month, used, limit };
  }

  async release(uid: string, paperId: string, month: string): Promise<void> {
    await this.db
      .prepare("DELETE FROM quota_usage WHERE uid = ?1 AND month = ?2 AND paper_id = ?3")
      .bind(uid, month, paperId)
      .run();
  }
}
