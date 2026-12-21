import { defineConfig } from "vitest/config";

// Plain Node: the Worker logic is pure TS; D1 comes from wrangler's local
// platform proxy (test/helpers.ts) and the AI providers are faked.
export default defineConfig({
  test: {
    include: ["test/**/*.test.ts"],
    testTimeout: 30_000,
    hookTimeout: 60_000,
  },
});
