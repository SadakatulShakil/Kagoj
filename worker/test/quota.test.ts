import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { AppError } from "../src/errors";
import { dhakaMonth, nextDhakaMonthStart, QuotaStore } from "../src/quota";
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
    expect((await q.reserve("u1", "p1", 2, NOW)).isNew).toBe(true);
    expect((await q.reserve("u1", "p2", 2, NOW)).used).toBe(2);
    await expect(q.reserve("u1", "p3", 2, NOW)).rejects.toMatchObject({
      code: "quota_user",
      retryAt: "2026-12-31T18:00:00.000Z",
    });
  });

  it("re-reading a counted paper is free, even at the limit", async () => {
    const r = await new QuotaStore(db).reserve("u1", "p1", 2, NOW);
    expect(r).toMatchObject({ isNew: false, used: 2 });
  });

  it("release gives the slot back", async () => {
    const q = new QuotaStore(db);
    await q.release("u1", "p2", "2026-12");
    expect((await q.reserve("u1", "p3", 2, NOW)).isNew).toBe(true);
  });

  it("users and months are separate", async () => {
    const q = new QuotaStore(db);
    expect((await q.reserve("u2", "p1", 2, NOW)).isNew).toBe(true);
    expect((await q.reserve("u1", "p9", 2, new Date("2027-01-02T00:00:00Z"))).isNew).toBe(true);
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
});
