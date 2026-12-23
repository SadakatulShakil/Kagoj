-- Phase 9: "Ask" — questions about the user's own papers.

-- One row per AI question in a month (its own quota, separate from paper
-- reads). request_id comes from the app, so a retry of the same question is
-- not counted twice. Holds work like quota_usage: unconfirmed while the model
-- runs, confirmed on success, stale after QUOTA_HOLD_MS.
CREATE TABLE ask_usage (
  uid        TEXT    NOT NULL,
  month      TEXT    NOT NULL,  -- yyyy-MM, Asia/Dhaka
  request_id TEXT    NOT NULL,
  created_at INTEGER NOT NULL,  -- unix ms
  confirmed  INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (uid, month, request_id)
);

-- Which endpoint a logged request came from.
ALTER TABLE ai_requests ADD COLUMN task TEXT NOT NULL DEFAULT 'read_paper';
