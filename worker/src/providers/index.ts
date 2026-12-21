import type { Env } from "../env";
import { ClaudeProvider } from "./claude";
import type { AiProvider } from "./types";
import { WorkersAiProvider } from "./workers-ai";

/** Picks the backend from AI_PROVIDER; Workers AI unless set to "claude". */
export function createProvider(env: Env): AiProvider {
  switch ((env.AI_PROVIDER ?? "").trim().toLowerCase()) {
    case "claude":
      return new ClaudeProvider(env);
    case "":
    case "workers-ai":
      return new WorkersAiProvider(env);
    default:
      console.warn(JSON.stringify({ event: "config", warn: `unknown AI_PROVIDER "${env.AI_PROVIDER}", using workers-ai` }));
      return new WorkersAiProvider(env);
  }
}
