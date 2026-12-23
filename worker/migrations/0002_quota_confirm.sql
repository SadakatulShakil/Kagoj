-- A slot is held unconfirmed while the model runs and confirmed only when the
-- read succeeds. Unconfirmed rows stop counting after QUOTA_HOLD_MS (2 min):
-- a request cancelled mid-read (the app timed out and hung up, so the Worker
-- never ran its release) no longer leaks the user's slot.
-- Existing rows were all successful reads or in-flight holds: count them.
ALTER TABLE quota_usage ADD COLUMN confirmed INTEGER NOT NULL DEFAULT 1;
