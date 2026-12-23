# Kagoj Premium — setup (phase 10)

Premium is optional. You can ship with it set up and still leave the free plan as the
only thing most people use. Turn the offers off with Remote Config `premium_enabled =
false`; existing subscribers keep Premium either way.

## What the user gets

| | Free | Premium |
|---|---|---|
| AI-read papers / month | 20 (`FREE_MONTHLY_QUOTA`) | 300 fair use (`PREMIUM_MONTHLY_READS`) |
| AI questions / month | 30 (`FREE_MONTHLY_ASKS`) | 300 fair use (`PREMIUM_MONTHLY_ASKS`) |
| Papers over the limit | wait until the 1st | read right away |
| Save, search, reminders, local answers | always free | always free |

Neither plan changes Cloudflare's own daily limit. If the account's free Workers AI
allowance (10,000 neurons/day ≈ 300 reads) runs out, every user's papers show
"AI reading waiting" until 06:00 Dhaka (00:00 UTC). That is `quota_service` and never
triggers an upsell. If you get more users, move to Workers Paid ($5/month, then
$0.011 per 1,000 neurons, about $0.0004 per read).

## Suggested prices

| Product id | Base plan | Price (BDT) |
|---|---|---|
| `kagoj_premium_monthly` | monthly, auto-renewing | ৳99 |
| `kagoj_premium_yearly` | yearly, auto-renewing | ৳799 (≈ 33% off 12 × ৳99) |

The app shows the store's own formatted price and works out the saving shown on the
yearly card from the two store prices. If you change prices in Play Console, no app
release is needed.

## 1. Play Console: products

1. Upload a build that contains the billing library (any build from phase 10 on) to the
   **Internal testing** track. Play only lets you create subscriptions after that.
2. **Monetize → Products → Subscriptions → Create subscription**:
   - Product id `kagoj_premium_monthly`: add a base plan, auto-renewing, **1 month**,
     price ৳99. Set the grace period (recommended: 7 days) and the account hold.
     **Activate** the base plan.
   - Product id `kagoj_premium_yearly`: add a base plan, auto-renewing, **1 year**,
     price ৳799. **Activate** it.
   - Product ids are permanent and must match the Worker's `PREMIUM_PRODUCT_IDS` and
     `PremiumService.monthlyId` / `yearlyId`.
3. Optional: a free trial or intro offer. The app always shows the full base-plan
   price and lets Play show the offer during checkout.

## 2. Google Cloud: service account for the Worker

The Worker checks every purchase with the Google Play Developer API
(`purchases.subscriptionsv2.get`) before the app acknowledges it.

1. In Google Cloud (the project linked to Play Console, or any project): **APIs &
   Services → Enable "Google Play Android Developer API"**.
2. **IAM → Service accounts → Create**, e.g. `kagoj-play-verify`. It needs no Cloud roles.
3. Open the account → **Keys → Add key → JSON**, and download the file.
4. Play Console → **Users and permissions → Invite new users**: enter the service
   account's email. Under **App permissions**, add Kagoj with **View financial data**
   and **Manage orders and subscriptions**. Permissions can take up to 24 h to apply;
   until then verify fails with `upstream_error`.
5. Store the JSON key as a Worker secret, then delete the downloaded file:

   ```sh
   cd worker
   npx wrangler secret put PLAY_SERVICE_ACCOUNT_JSON < ~/Downloads/kagoj-play-verify-xxxx.json
   ```

## 3. Worker: migrate, then deploy

Migration `0004_premium.sql` adds `play_purchases` and two columns on `entitlements`.
Apply it **before** deploying the new code:

```sh
cd worker
npm run typecheck && npm test
npm run db:migrate:remote
npx wrangler deploy
```

Vars in `worker/wrangler.jsonc`: `PREMIUM_MONTHLY_READS`, `PREMIUM_MONTHLY_ASKS`,
`PLAY_PACKAGE_NAME` (`com.xpresolab.kagoj`), and `PREMIUM_PRODUCT_IDS`.

Endpoints (Firebase ID token required; they work while `AI_ENABLED` is off):

- `POST /v1/premium/verify` `{platform: "android", productId, purchaseToken}` →
  `{premium, premiumUntil, productId, state, autoRenewing}`. A fake or wrong-app token
  returns `402 purchase_invalid`.
- `GET /v1/premium/status` → `{premium, premiumUntil, productId, autoRenewing, month,
  reads: {used, limit}, asks: {used, limit}}`.

Premium counts while Google says ACTIVE, IN_GRACE_PERIOD, or CANCELED (until expiry).
A restore on a new phone moves the purchase to that phone's anonymous user.

## 4. Remote Config

| Key | Default | Meaning |
|---|---|---|
| `premium_enabled` | `true` | Shows the upgrade banner, the monthly sheet and the buy buttons |

## 5. Testing purchases

1. Play Console → **Settings → License testing**: add the Google accounts on the test
   phones. Their purchases are free, and subscriptions renew quickly: monthly every
   5 minutes, and they cancel after 6 renewals.
2. Install the app **from the internal testing track** (Play Store link). A sideloaded
   APK can't buy.
3. Things to check:
   - Premium page → yearly → Subscribe → the Play sheet shows "test card" → the app
     shows "Welcome to Premium". D1 `entitlements` now has a row with
     `source = 'play'`.
   - Restore on a second phone with the same Google account: Premium moves over.
   - Cancel in the Play Store app: the page shows "Won't renew"; after expiry the plan
     goes back to free on the next app start.
   - The test card "Slow test card, declines after a few minutes": you see "Payment is
     pending", and nothing is acknowledged.
   - At 20 papers in a month, add one more: the vault banner and the one-time sheet
     appear. After an upgrade the waiting papers are read straight away.

Useful D1 queries:

```sh
npx wrangler d1 execute kagoj-quota --remote --command \
  "SELECT uid, product_id, state, datetime(expiry_ms/1000,'unixepoch') AS until FROM play_purchases ORDER BY updated_at DESC LIMIT 20"
```

## App side (for reference)

- `lib/core/premium/`: `StoreGateway` (wraps `in_app_purchase`), `PremiumApi`
  (Worker), and `PremiumService` (state, cached in prefs; verify → acknowledge → release
  waiting papers).
- `/premium` (`lib/features/premium/`). Entry points: the vault banner and the monthly
  sheet (only for `quota_user` waits), and the Ask quota error.
- iOS builds compile, but the page says "coming soon"; the Worker rejects
  `platform: "ios"`.
