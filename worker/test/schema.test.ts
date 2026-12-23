import { describe, expect, it } from "vitest";
import { AppError } from "../src/errors";
import { extractJsonObject, PAPER_READ_JSON_SCHEMA, PAPER_TYPES, parseAskResult, parsePaperRead } from "../src/schema";
import { validRead } from "./helpers";

describe("parsePaperRead", () => {
  it("accepts a valid read unchanged", () => {
    expect(parsePaperRead(validRead)).toEqual(validRead);
  });

  it("drops invalid items instead of failing the whole read", () => {
    const r = parsePaperRead({
      ...validRead,
      fields: [
        ...validRead.fields,
        { key: "Bad Key!", label: "x", value: "y", value_type: "text", confidence: 1 },
        { key: "empty", label: "x", value: "  ", value_type: "text", confidence: 1 },
        { key: "due_date", label: "dup", value: "2027-01-01", value_type: "date", confidence: 1 },
        "not an object",
      ],
      reminders: [{ title: "x", date: "28/12/2026", repeat: "none" }, ...validRead.reminders],
    });
    expect(r.fields.map((f) => f.key)).toEqual(["due_date", "amount"]);
    expect(r.reminders).toHaveLength(1);
  });

  it("normalises keys, enums, confidence and fake dates", () => {
    const r = parsePaperRead({
      ...validRead,
      paper_type: "passport",
      language: "fr",
      fields: [
        { key: "Account No", label: "হিসাব নং", value: "12345", value_type: "iban", confidence: 7 },
        { key: "issue_date", label: "তারিখ", value: "2026-02-30", value_type: "date", confidence: -1 },
      ],
    });
    expect(r.paper_type).toBe("other");
    expect(r.language).toBe("mixed");
    expect(r.fields[0]).toMatchObject({ key: "account_no", value_type: "text", confidence: 1 });
    expect(r.fields[1]).toMatchObject({ value_type: "text", confidence: 0 });
  });

  it("rejects a non-object or missing fields array", () => {
    expect(() => parsePaperRead([])).toThrow(AppError);
    expect(() => parsePaperRead({ ...validRead, fields: undefined })).toThrow(/invalid|schema/);
  });

  it("schema enums match the validator", () => {
    expect(PAPER_READ_JSON_SCHEMA.properties.paper_type.enum).toEqual([...PAPER_TYPES]);
  });
});

describe("extractJsonObject", () => {
  it("strips fences and chatter", () => {
    expect(extractJsonObject('Sure!\n```json\n{"a":1}\n```')).toEqual({ a: 1 });
  });

  it("throws invalid_ai_response on garbage", () => {
    try {
      extractJsonObject("no json here");
      expect.unreachable();
    } catch (e) {
      expect((e as AppError).code).toBe("invalid_ai_response");
    }
    expect(() => extractJsonObject("{broken")).toThrow(AppError);
  });
});

describe("parseAskResult", () => {
  it("keeps only sent ids, de-duplicated; trims the answer", async () => {
    
    const r = parseAskResult({ answer: "  ok  ", found: true, paper_ids: ["a", "a", "x", 3] }, new Set(["a"]));
    expect(r).toEqual({ answer: "ok", found: true, paper_ids: ["a"] });
  });

  it("a missing answer is invalid_ai_response", async () => {
    
    expect(() => parseAskResult({ found: false }, new Set())).toThrow(/ask schema/);
  });
});
