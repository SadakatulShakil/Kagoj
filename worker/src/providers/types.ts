import type { AskRequest, AskResult, PaperRead } from "../schema";

export interface ReadImage {
  /** Base64, no data: prefix. */
  base64: string;
  mimeType: "image/jpeg" | "image/png" | "image/webp";
}

export interface ReadInput {
  images: ReadImage[];
  locale: string;
  maxOutputTokens: number;
  now: Date;
}

export interface ReadUsage {
  inputTokens: number | null;
  outputTokens: number | null;
  /** Workers AI only. */
  neurons: number | null;
  /** Estimated cost of this request in USD (neurons above the free allocation, or tokens). */
  estUsd: number | null;
}

export interface ReadOutput {
  result: PaperRead;
  model: string;
  usage: ReadUsage;
}

export interface AskInput {
  request: AskRequest;
  maxOutputTokens: number;
  now: Date;
}

export interface AskOutput {
  result: AskResult;
  model: string;
  usage: ReadUsage;
}

/**
 * One AI backend. Implementations throw AppError with these codes only:
 * quota_service, safety_blocked, invalid_ai_response, upstream_error.
 * On an error after the model ran, they attach the usage to the error
 * (see [UsageCarrier]) so cost is still logged.
 */
export interface AiProvider {
  readonly name: "workers-ai" | "claude";
  readonly model: string;
  read(input: ReadInput): Promise<ReadOutput>;
  /** Text-only question over the given paper data. */
  ask(input: AskInput): Promise<AskOutput>;
}

export interface UsageCarrier {
  usage?: ReadUsage;
}
