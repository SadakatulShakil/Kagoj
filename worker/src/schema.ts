import { z } from "zod";
import { AppError } from "./errors";

/**
 * Output contract of a paper read. Enum values mirror the app's Dart enums
 * (lib/database/enums.dart) — never rename, only append.
 */
export const PAPER_TYPES = [
  "bill",
  "ticket",
  "nid",
  "warranty",
  "receipt",
  "schoolNotice",
  "deed",
  "prescription",
  "other",
] as const;

export const VALUE_TYPES = ["text", "date", "amount", "phone", "idNumber", "number", "address"] as const;

export const REPEATS = ["none", "monthly", "yearly"] as const;

export const LANGUAGES = ["bn", "en", "mixed"] as const;

export const LIMITS = { fields: 30, reminders: 5, title: 120, summary: 400, label: 80, value: 500 } as const;

/**
 * JSON Schema given to the model (in the prompt for Workers AI, as
 * `output_config.format` for Claude). Kept to the subset every provider
 * accepts: types, enums, required, additionalProperties: false. Length and
 * format rules are enforced by [parsePaperRead] instead.
 */
export const PAPER_READ_JSON_SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: ["paper_type", "title", "summary", "language", "fields", "reminders"],
  properties: {
    paper_type: { type: "string", enum: [...PAPER_TYPES] },
    title: { type: "string", description: "Short name of the paper, in the paper's main language" },
    summary: { type: "string", description: "One or two sentences on what the paper is" },
    language: { type: "string", enum: [...LANGUAGES] },
    fields: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["key", "label", "value", "value_type", "confidence"],
        properties: {
          key: { type: "string", description: "snake_case English key, e.g. due_date, account_no, amount" },
          label: { type: "string", description: "Label as printed on the paper (may be Bangla)" },
          value: { type: "string", description: "Dates as YYYY-MM-DD, amounts as digits only" },
          value_type: { type: "string", enum: [...VALUE_TYPES] },
          confidence: { type: "number", description: "0 to 1" },
        },
      },
    },
    reminders: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["title", "date", "repeat"],
        properties: {
          title: { type: "string" },
          date: { type: "string", description: "YYYY-MM-DD" },
          repeat: { type: "string", enum: [...REPEATS] },
        },
      },
    },
  },
} as const;

const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;
const SNAKE_KEY = /^[a-z][a-z0-9_]{0,47}$/;

function isRealDate(s: string): boolean {
  if (!ISO_DATE.test(s)) return false;
  const d = new Date(`${s}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().startsWith(s);
}

const trimmed = (max: number) => z.string().transform((s) => s.trim().slice(0, max));

const FieldSchema = z
  .object({
    key: z.string().transform((s) => s.trim().toLowerCase().replace(/[\s-]+/g, "_")).pipe(z.string().regex(SNAKE_KEY)),
    label: trimmed(LIMITS.label),
    value: trimmed(LIMITS.value).pipe(z.string().min(1)),
    value_type: z.enum(VALUE_TYPES).catch("text"),
    confidence: z.number().catch(0.5).transform((n) => Math.min(1, Math.max(0, n))),
  })
  .transform((f) =>
    // A "date" that isn't a real YYYY-MM-DD is kept, but as text.
    f.value_type === "date" && !isRealDate(f.value) ? { ...f, value_type: "text" as const } : f,
  );

const ReminderSchema = z.object({
  title: trimmed(LIMITS.title).pipe(z.string().min(1)),
  date: z.string().trim().refine(isRealDate),
  repeat: z.enum(REPEATS).catch("none"),
});

const PaperReadSchema = z.object({
  paper_type: z.enum(PAPER_TYPES).catch("other"),
  title: trimmed(LIMITS.title),
  summary: trimmed(LIMITS.summary).catch(""),
  language: z.enum(LANGUAGES).catch("mixed"),
  fields: z.array(z.unknown()),
  reminders: z.array(z.unknown()).catch([]),
});

export type PaperField = z.output<typeof FieldSchema>;
export type PaperReminder = z.output<typeof ReminderSchema>;
export interface PaperRead {
  paper_type: (typeof PAPER_TYPES)[number];
  title: string;
  summary: string;
  language: (typeof LANGUAGES)[number];
  fields: PaperField[];
  reminders: PaperReminder[];
}

/** Pulls the JSON object out of model text (tolerates ``` fences / chatter). */
export function extractJsonObject(text: string): unknown {
  const start = text.indexOf("{");
  const end = text.lastIndexOf("}");
  if (start < 0 || end <= start) throw new AppError("invalid_ai_response", "no JSON object in output");
  try {
    return JSON.parse(text.slice(start, end + 1));
  } catch (e) {
    throw new AppError("invalid_ai_response", "output is not valid JSON", undefined, e);
  }
}

/**
 * Strict on structure (an object with the top-level keys), lenient on
 * items: an invalid field or reminder is dropped rather than failing the
 * whole (already paid for) read. Duplicate field keys keep the first.
 */
export function parsePaperRead(raw: unknown): PaperRead {
  const top = PaperReadSchema.safeParse(raw);
  if (!top.success) {
    throw new AppError("invalid_ai_response", `schema: ${top.error.issues[0]?.path.join(".") ?? "?"}`);
  }
  const seen = new Set<string>();
  const fields: PaperField[] = [];
  for (const item of top.data.fields) {
    const f = FieldSchema.safeParse(item);
    if (!f.success || seen.has(f.data.key)) continue;
    seen.add(f.data.key);
    fields.push(f.data);
    if (fields.length === LIMITS.fields) break;
  }
  const reminders: PaperReminder[] = [];
  for (const item of top.data.reminders) {
    const r = ReminderSchema.safeParse(item);
    if (r.success) reminders.push(r.data);
    if (reminders.length === LIMITS.reminders) break;
  }
  return { ...top.data, fields, reminders };
}
