-- Kagoj AI proxy schema.

-- One row per paper successfully AI-read by a user in a month.
-- The primary key makes retries / re-reads of the same paper free.
CREATE TABLE quota_usage (
  uid        TEXT    NOT NULL,
  month      TEXT    NOT NULL,  -- yyyy-MM, Asia/Dhaka
  paper_id   TEXT    NOT NULL,
  created_at INTEGER NOT NULL,  -- unix ms
  PRIMARY KEY (uid, month, paper_id)
);

-- Premium users skip the free quota (filled by the purchase flow, phase 10).
CREATE TABLE entitlements (
  uid           TEXT PRIMARY KEY,
  premium_until INTEGER NOT NULL,  -- unix ms
  updated_at    INTEGER NOT NULL
);

-- One row per /v1/read request: cost and outcome measurement.
CREATE TABLE ai_requests (
  id             INTEGER PRIMARY KEY AUTOINCREMENT,
  created_at     INTEGER NOT NULL,
  uid            TEXT    NOT NULL,
  paper_id       TEXT,
  provider       TEXT    NOT NULL,
  model          TEXT,
  prompt_version TEXT,
  image_count    INTEGER NOT NULL DEFAULT 0,
  image_bytes    INTEGER NOT NULL DEFAULT 0,
  input_tokens   INTEGER,
  output_tokens  INTEGER,
  neurons        REAL,
  est_usd        REAL,
  latency_ms     INTEGER NOT NULL,
  outcome        TEXT    NOT NULL,  -- ok | error code
  counted        INTEGER NOT NULL DEFAULT 0  -- 1 = consumed a new quota slot
);

CREATE INDEX idx_ai_requests_created ON ai_requests (created_at);
CREATE INDEX idx_ai_requests_paper ON ai_requests (paper_id);
