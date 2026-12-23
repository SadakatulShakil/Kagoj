-- Phase 10: Google Play subscriptions.

-- One row per Play purchase token, as last verified with Google. The token
-- belongs to the uid that verified it most recently: anonymous sign-in gives
-- a reinstall a new uid, and "Restore purchases" moves premium there.
CREATE TABLE play_purchases (
  purchase_token TEXT    PRIMARY KEY,
  uid            TEXT    NOT NULL,
  product_id     TEXT    NOT NULL,
  state          TEXT    NOT NULL,  -- Google subscriptionState, e.g. SUBSCRIPTION_STATE_ACTIVE
  expiry_ms      INTEGER,           -- entitlement end (unix ms)
  auto_renewing  INTEGER NOT NULL DEFAULT 0,
  linked_token   TEXT,              -- the token this one replaced (resubscribe / plan change)
  test           INTEGER NOT NULL DEFAULT 0,  -- license-tester purchase
  updated_at     INTEGER NOT NULL
);

CREATE INDEX idx_play_purchases_uid ON play_purchases (uid);

-- Which product / store granted premium (entitlements.premium_until stays the source of truth).
ALTER TABLE entitlements ADD COLUMN product_id TEXT;
ALTER TABLE entitlements ADD COLUMN source TEXT;
