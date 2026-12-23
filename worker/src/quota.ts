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

/** How long an unconfirmed slot keeps counting (a read takes ~10 s; the app gives up at 90 s). */
export const QUOTA_HOLD_MS = 2 * 60 * 1000;

export interface Reservation {
  /** This request holds an unconfirmed slot: confirm on success, release on failure. */
  held: boolean;
  premium: boolean;
  month: string;
  used: number;
  limit: number;
}

/** Which monthly counter: paper reads (per paper) or questions (per request). */
export interface QuotaKind {
  table: "quota_usage" | "ask_usage";
  key: "paper_id" | "request_id";
  what: string;
}

export const READ_QUOTA: QuotaKind = { table: "quota_usage", key: "paper_id", what: "paper reads" };
export const ASK_QUOTA: QuotaKind = { table: "ask_usage", key: "request_id", what: "AI questions" };

/**
 * Monthly free quota per uid, kept in D1. One store per [QuotaKind]; the
 * table and column names are constants, never user input.
 *
 * A slot is held (unconfirmed) atomically *before* the model runs — one INSERT
 * that only succeeds while the live count is under the limit, so concurrent
 * requests can't overshoot. Success confirms it; failure releases it. A request
 * cancelled mid-read (client hung up) never runs either, so an unconfirmed slot
 * stops counting after [QUOTA_HOLD_MS]. Re-reading a confirmed paper is free.
 */
export class QuotaStore {
  private readonly t: string;
  private readonly k: string;

  constructor(
    private readonly db: D1Database,
    private readonly kind: QuotaKind = READ_QUOTA,
  ) {
    this.t = kind.table;
    this.k = kind.key;
  }

  async isPremium(uid: string, now: Date): Promise<boolean> {
    const row = await this.db
      .prepare("SELECT premium_until FROM entitlements WHERE uid = ?1")
      .bind(uid)
      .first<{ premium_until: number }>();
    return row != null && row.premium_until > now.getTime();
  }

  /**
   * Holds a slot for [itemId] under [limit] (free) or [premiumLimit]
   * (premium fair use) for this month.
   */
  async reserve(
    uid: string,
    itemId: string,
    limit: number,
    now: Date,
    premiumLimit: number = Number.MAX_SAFE_INTEGER,
  ): Promise<Reservation> {
    const month = dhakaMonth(now);
    const premium = await this.isPremium(uid, now);
    const cap = premium ? premiumLimit : limit;
    const t = now.getTime();
    const staleBefore = t - QUOTA_HOLD_MS;

    // Expired holds (cancelled requests) give their slot back.
    await this.db
      .prepare(`DELETE FROM ${this.t} WHERE uid = ?1 AND month = ?2 AND confirmed = 0 AND created_at <= ?3`)
      .bind(uid, month, staleBefore)
      .run();

    const existing = await this.db
      .prepare(`SELECT confirmed FROM ${this.t} WHERE uid = ?1 AND month = ?2 AND ${this.k} = ?3`)
      .bind(uid, month, itemId)
      .first<number>("confirmed");

    let held: boolean;
    if (existing === 1) {
      held = false; // already counted: re-read is free
    } else if (existing === 0) {
      // A retry of a read still held by an earlier (maybe cancelled) request: take it over.
      await this.db
        .prepare(`UPDATE ${this.t} SET created_at = ?4 WHERE uid = ?1 AND month = ?2 AND ${this.k} = ?3 AND confirmed = 0`)
        .bind(uid, month, itemId, t)
        .run();
      held = true;
    } else {
      const insert = await this.db
        .prepare(
          `INSERT OR IGNORE INTO ${this.t} (uid, month, ${this.k}, created_at, confirmed)
           SELECT ?1, ?2, ?3, ?4, 0
           WHERE (SELECT COUNT(*) FROM ${this.t} WHERE uid = ?1 AND month = ?2) < ?5`,
        )
        .bind(uid, month, itemId, t, cap)
        .run();
      if ((insert.meta.changes ?? 0) === 0) {
        throw new AppError(
          "quota_user",
          `${premium ? "premium" : "free"} ${this.kind.what} (${cap}) used for ${month}`,
          nextDhakaMonthStart(now),
        );
      }
      held = true;
    }

    const used =
      (await this.db
        .prepare(`SELECT COUNT(*) AS n FROM ${this.t} WHERE uid = ?1 AND month = ?2`)
        .bind(uid, month)
        .first<number>("n")) ?? 0;
    return { held, premium, month, used, limit: cap };
  }

  /**
   * Counts the paper after a successful read. Upsert: the hold may have been
   * released by an overlapping failed request. True when newly counted.
   */
  /** Slots counted this month (confirmed + live holds). */
  async used(uid: string, now: Date): Promise<number> {
    return (
      (await this.db
        .prepare(`SELECT COUNT(*) AS n FROM ${this.t} WHERE uid = ?1 AND month = ?2`)
        .bind(uid, dhakaMonth(now))
        .first<number>("n")) ?? 0
    );
  }

  async confirm(uid: string, itemId: string, month: string, now: Date): Promise<boolean> {
    const r = await this.db
      .prepare(
        `INSERT INTO ${this.t} (uid, month, ${this.k}, created_at, confirmed) VALUES (?1, ?2, ?3, ?4, 1)
         ON CONFLICT (uid, month, ${this.k}) DO UPDATE SET confirmed = 1 WHERE confirmed = 0`,
      )
      .bind(uid, month, itemId, now.getTime())
      .run();
    return (r.meta.changes ?? 0) > 0;
  }

  /** Gives back an unconfirmed hold; never un-counts a confirmed paper. */
  async release(uid: string, itemId: string, month: string): Promise<void> {
    await this.db
      .prepare(`DELETE FROM ${this.t} WHERE uid = ?1 AND month = ?2 AND ${this.k} = ?3 AND confirmed = 0`)
      .bind(uid, month, itemId)
      .run();
  }
}
