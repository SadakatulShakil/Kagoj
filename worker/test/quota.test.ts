import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { AppError } from "../src/errors";
import { dhakaMonth, nextDhakaMonthStart, QUOTA_HOLD_MS, QuotaStore } from "../src/quota";
import { testDb } from "./helpers";

let db: D1Database;
let dispose: () => Promise<void>;

beforeAll(async () => {
  ({ db, dispose } = await testDb());
});
afterAll(() => dispose());

const NOW = new Date("2026-12-21T10:00:00Z");

describe("dhaka month", () => {
  it("rolls over at 00:00 Dhaka (18:00 UTC)", () => {
    expect(dhakaMonth(new Date("2026-12-31T17:59:00Z"))).toBe("2026-12");
    expect(dhakaMonth(new Date("2026-12-31T18:00:00Z"))).toBe("2027-01");
    expect(nextDhakaMonthStart(NOW)).toBe("2026-12-31T18:00:00.000Z");
  });
});

describe("QuotaStore", () => {
  it("counts new papers up to the limit, then refuses", async () => {
    const q = new QuotaStore(db);
    expect((await q.reserve("u1", "p1", 2, NOW)).held).toBe(true);
    expect(await q.confirm("u1", "p1", "2026-12", NOW)).toBe(true);
    expect((await q.reserve("u1", "p2", 2, NOW)).used).toBe(2);
    await expect(q.reserve("u1", "p3", 2, NOW)).rejects.toMatchObject({
      code: "quota_user",
      retryAt: "2026-12-31T18:00:00.000Z",
    });
  });

  it("re-reading a counted paper is free, even at the limit", async () => {
    const r = await new QuotaStore(db).reserve("u1", "p1", 2, NOW);
    expect(r).toMatchObject({ held: false, used: 2 });
  });

  it("release gives the slot back", async () => {
    const q = new QuotaStore(db);
    await q.release("u1", "p2", "2026-12");
    expect((await q.reserve("u1", "p3", 2, NOW)).held).toBe(true);
  });

  it("users and months are separate", async () => {
    const q = new QuotaStore(db);
    expect((await q.reserve("u2", "p1", 2, NOW)).held).toBe(true);
    expect((await q.reserve("u1", "p9", 2, new Date("2027-01-02T00:00:00Z"))).held).toBe(true);
  });

  it("premium users have no limit", async () => {
    await db
      .prepare("INSERT INTO entitlements (uid, premium_until, updated_at) VALUES (?1, ?2, ?3)")
      .bind("u3", NOW.getTime() + 86_400_000, NOW.getTime())
      .run();
    const q = new QuotaStore(db);
    for (const p of ["a", "b", "c"]) {
      expect((await q.reserve("u3", p, 1, NOW)).premium).toBe(true);
    }
  });

  it("an expired premium falls back to the free limit", async () => {
    await db
      .prepare("INSERT INTO entitlements (uid, premium_until, updated_at) VALUES (?1, ?2, ?3)")
      .bind("u4", NOW.getTime() - 1, NOW.getTime())
      .run();
    const q = new QuotaStore(db);
    await q.reserve("u4", "a", 1, NOW);
    await expect(q.reserve("u4", "b", 1, NOW)).rejects.toBeInstanceOf(AppError);
  });

  describe("held slots (request cancelled mid-read)", () => {
    const later = (ms: number) => new Date(NOW.getTime() + ms);

    it("an abandoned hold counts for 2 minutes, then frees the slot", async () => {
      const q = new QuotaStore(db);
      await q.reserve("c1", "lost", 1, NOW); // the Worker is cancelled: no confirm, no release
      await expect(q.reserve("c1", "other", 1, later(QUOTA_HOLD_MS - 1))).rejects.toMatchObject({
        code: "quota_user",
      });
      expect((await q.reserve("c1", "other", 1, later(QUOTA_HOLD_MS))).held).toBe(true);
    });

    it("a retry takes over its own hold without using another slot", async () => {
      const q = new QuotaStore(db);
      await q.reserve("c2", "p", 1, NOW);
      const retry = await q.reserve("c2", "p", 1, later(45_000));
      expect(retry).toMatchObject({ held: true, used: 1 });
      expect(await q.confirm("c2", "p", "2026-12", later(55_000))).toBe(true);
      // Counted for good: it no longer expires, and a re-read is free.
      expect(await q.reserve("c2", "p", 1, later(10 * QUOTA_HOLD_MS))).toMatchObject({ held: false, used: 1 });
    });

    it("a late failure never un-counts a paper another request confirmed", async () => {
      const q = new QuotaStore(db);
      await q.reserve("c3", "p", 1, NOW);
      await q.reserve("c3", "p", 1, later(1_000));
      await q.confirm("c3", "p", "2026-12", later(2_000));
      await q.release("c3", "p", "2026-12");
      expect(await q.reserve("c3", "p", 1, later(3_000))).toMatchObject({ held: false, used: 1 });
    });

    it("confirm after an overlapping release still counts the paper once", async () => {
      const q = new QuotaStore(db);
      await q.reserve("c4", "p", 2, NOW);
      await q.release("c4", "p", "2026-12");
      expect(await q.confirm("c4", "p", "2026-12", later(1_000))).toBe(true);
      expect(await q.confirm("c4", "p", "2026-12", later(2_000))).toBe(false);
      expect((await q.reserve("c4", "q", 2, later(3_000))).used).toBe(2);
    });
  });
});
