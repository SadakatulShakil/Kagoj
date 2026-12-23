import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { getPlatformProxy } from "wrangler";
import type { Env } from "../src/env";

const here = (p: string) => fileURLToPath(new URL(p, import.meta.url));

/** A fresh in-memory local D1 with the migrations applied. */
export async function testDb(): Promise<{ db: D1Database; dispose: () => Promise<void> }> {
  const proxy = await getPlatformProxy<{ DB: D1Database }>({
    configPath: here("./wrangler.test.jsonc"),
    persist: false,
    remoteBindings: false,
    envFiles: [],
  });
  const sql = ["0001_init.sql", "0002_quota_confirm.sql", "0003_ask.sql", "0004_premium.sql"]
    .map((f) => readFileSync(here(`../migrations/${f}`), "utf8"))
    .join(";\n");
  const statements = sql
    .split(";")
    .map((s) => s.replace(/--.*$/gm, "").trim())
    .filter(Boolean);
  for (const s of statements) await proxy.env.DB.prepare(s).run();
  return { db: proxy.env.DB, dispose: () => proxy.dispose() };
}

export function testEnv(db: D1Database, overrides: Partial<Env> = {}): Env {
  return {
    AI: {} as Ai,
    DB: db,
    FIREBASE_PROJECT_ID: "kagoj-64762",
    FREE_MONTHLY_QUOTA: "2",
    MAX_IMAGES: "1",
    ...overrides,
  };
}

export function fakeCtx(): ExecutionContext & { flush: () => Promise<void> } {
  const pending: Promise<unknown>[] = [];
  return {
    waitUntil: (p: Promise<unknown>) => void pending.push(p),
    passThroughOnException: () => {},
    props: {},
    flush: async () => {
      await Promise.all(pending);
    },
  } as unknown as ExecutionContext & { flush: () => Promise<void> };
}

export const validRead = {
  paper_type: "bill",
  title: "ডেসকো বিদ্যুৎ বিল",
  summary: "নভেম্বর ২০২৬ এর বিদ্যুৎ বিল",
  language: "bn",
  fields: [
    { key: "due_date", label: "শেষ তারিখ", value: "2026-12-28", value_type: "date", confidence: 0.92 },
    { key: "amount", label: "মোট টাকা", value: "1450", value_type: "amount", confidence: 0.88 },
  ],
  reminders: [{ title: "বিদ্যুৎ বিল দিন", date: "2026-12-28", repeat: "monthly" }],
};
