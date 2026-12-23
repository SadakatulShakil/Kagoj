# Kagoj — setup for Phase 5 (AI reading)

Project: **kagoj-64762** · Android package: **com.xpresolab.kagoj**

AI reading goes through **our own Cloudflare Worker** (`/worker`), not Firebase AI
Logic. The app sends the Worker a small copy of the paper (~1024px, ~150 KB) and
a Firebase ID token. The Worker checks the token, counts the monthly free quota
in its D1 database, reads the paper with Workers AI (or Claude later), and logs
what each request cost.

- **Part A** is in the Firebase console: sign-in and Remote Config.
- **Part B** is in Cloudflare: the Worker, its database, and cost controls.

Each step ends with **✅ Check**: what you should see when it worked. At the end
there is a list of things to send back to Claude.

> **Test with dummy papers first.** Before you send real NIDs, bills or
> prescriptions, check that the provider's data terms say inputs are not used
> for training (Step B1).

---

## Part A: Firebase

The Spark (free) plan is enough for Part A. Gemini is no longer used, so
**Blaze, AI Logic and the Gemini quota are not needed**. If you already turned
on AI Logic, see Step A5.

### Step A1: Enable Anonymous sign-in

Each install signs in anonymously. The Worker uses that identity to know who is
calling and to count their monthly quota.

1. Firebase console → **Build → Authentication** → **Get started**.
2. **Sign-in method** tab → **Anonymous** → **Enable** → **Save**.
3. Authentication → **Settings** → **User account management** → leave
   **"Enable create (sign-up)"** on.

✅ Check: Anonymous shows **Enabled**.

### Step A2: SHA fingerprints

In a terminal at the project root:

```bash
cd android && ./gradlew signingReport
```

Under **Variant: debug**, copy the **SHA1** and **SHA-256** values. Then go to
Firebase console → ⚙️ **Project settings** → **Your apps** → the Android app →
**Add fingerprint**, and add both. Do the same for the release keystore and for
Play App Signing (Play Console → *Test and release → App integrity*) before you
publish.

After that, **download google-services.json again** and replace
`android/app/google-services.json`.

✅ Check: both fingerprints are listed under the Android app.

### Step A3: Remote Config

1. Firebase console → **Run → Remote Config** → **Create configuration**.
2. Add these parameters, then **Publish changes**. You fill in `ai_proxy_url`
   in Step B5.

| Key | Type | Default value | What it does |
|---|---|---|---|
| `ai_enabled` | Boolean | `true` | App-side kill switch. `false` = papers still save, AI waits |
| `ai_proxy_url` | String | *(empty for now)* | Worker URL. Empty = AI waits |
| `ai_image_long_side` | Number | `1024` | Long side (px) of the copy sent for reading |
| `ai_image_target_kb` | Number | `150` | Target size of that copy; quality steps down to fit |
| `ai_timeout_seconds` | Number | `90` | How long the app waits for the Worker (keep below the Worker's 2-min quota hold) |
| `free_monthly_quota` | Number | `20` | Shown in the app only; the Worker enforces its own value |
| `ask_ai_enabled` | Boolean | `true` | Phase 9: the "Ask AI" button (local answers always work) |
| `free_monthly_asks` | Number | `30` | Shown in the app only; the Worker enforces `FREE_MONTHLY_ASKS` |
| `premium_enabled` | Boolean | `true` | Phase 10: show Premium offers (subscribers keep premium either way) |
| `privacy_policy_url` | String | *(empty)* | Phase 12: public web copy of the privacy policy (Play Store needs one); Settings links to it when set |
| `min_supported_version` | String | `1.0.0` | Older app versions must update |

If you created `ai_model_primary`, `ai_model_fallback` or
`ai_max_output_tokens` earlier, delete them. The model is now chosen in the
Worker.

✅ Check: Remote Config shows the 7 parameters, status **Published**.

### Step A4: Restrict the Android API key

1. Open <https://console.cloud.google.com/apis/credentials?project=kagoj-64762>
   → **Android key (auto created by Firebase)**.
2. **Application restrictions → Android apps** → add package
   `com.xpresolab.kagoj` and the SHA-1 values from Step A2.
3. **API restrictions → Restrict key** → tick these APIs:
   - Identity Toolkit API
   - Token Service API
   - Firebase Installations API
   - Firebase Remote Config API
   - Firebase Crashlytics API
   - Cloud Firestore API (needed only if a later phase uses it)
4. Click **Save**. The change takes about 5 minutes to apply.

✅ Check: the key shows the "Android apps" and "N APIs" restrictions.

### Step A5: Only if you enabled AI Logic earlier

The app no longer calls Gemini. To avoid surprise charges:

- Firebase console → **AI → AI Logic**: leave it unused, or disable the
  *Firebase AI Logic API* at
  <https://console.cloud.google.com/apis/dashboard?project=kagoj-64762>.
- Keep any budget alert you created; it costs nothing.

App Check (Play Integrity) is optional now, because the Worker checks the
Firebase ID token instead. It can be added to the Worker later as extra
hardening.

---

## Part B: Cloudflare Worker

You need Node 20+. Every command below runs in the `worker/` folder.

### Step B1: Cloudflare account, plan and data terms

1. Create or open a Cloudflare account at <https://dash.cloudflare.com>.
2. **Free plan:** Workers AI includes **10,000 neurons per day**, reset at 00:00
   UTC. When that is used up, the Worker answers `quota_service` and the app
   keeps the paper as "AI reading waiting" until the next UTC day. This is fine
   for development.
3. **For launch:** **Workers & Pages → Plans → Workers Paid** (USD 5/month).
   Above the free 10,000 neurons per day, the price is **USD 0.011 per 1,000
   neurons**.
4. Read the Workers AI data-use terms in Cloudflare's docs (Workers AI →
   *Privacy*) and confirm that inputs are not used to train models. Do the same
   for Anthropic's API terms before you switch to Claude.

**Rough cost per paper** (check it with the query in Step B7). With the default
model `@cf/google/gemma-4-26b-a4b-it`, priced at 9,091 neurons per 1M input
tokens and 27,273 per 1M output tokens: about 1,500 input tokens and 400 output
tokens comes to roughly **25 neurons**. That is about 400 papers per day within
the free allocation, or about **USD 0.0003 per paper** above it.

✅ Check: you can see **Workers & Pages** and **AI** in the dashboard.

### Step B2: Install and log in

```bash
cd worker
npm install
npx wrangler login        # opens the browser
npm run typecheck && npm test
```

✅ Check: `wrangler login` reports success, and the tests show **all passed**.

### Step B3: Create the D1 database

```bash
npx wrangler d1 create kagoj-quota
```

Copy the `database_id` it prints into `worker/wrangler.jsonc` under
`d1_databases` → `database_id` (already done for the current database). Keep the
binding name `DB`; the Worker code reads `env.DB`, so ignore Wrangler's
suggested binding name. Then create the tables:

```bash
npm run db:migrate:remote
```

✅ Check: `npx wrangler d1 execute kagoj-quota --remote --command "SELECT name FROM sqlite_master WHERE type='table'"`
lists `quota_usage`, `entitlements` and `ai_requests`.

### Step B4: Deploy

```bash
npm run deploy
```

Wrangler prints the URL, for example `https://kagoj-ai.<your-subdomain>.workers.dev`.

✅ Check: `curl https://kagoj-ai.<your-subdomain>.workers.dev/health` returns
`{"ok":true,"provider":"workers-ai",...}`.

### Step B5: Point the app at the Worker

Firebase → **Remote Config** → set `ai_proxy_url` to the URL from Step B4, with
no trailing path → **Publish**.

✅ Check: in a debug build, capture a dummy bill. The Worker logs (Step B7) show
an `ai_read` line with `outcome: "ok"`.

### Step B6: Spend protection and kill switches

- **Billing alert:** Cloudflare dashboard → **Notifications** → **Add** →
  *Usage Based Billing* → Workers AI. Set a threshold, for example 1,000,000
  neurons (about USD 11).
- **Worker kill switch:** in `wrangler.jsonc` set `"AI_ENABLED": "false"` and
  run `npm run deploy`, or change the variable in the dashboard under
  *Worker → Settings → Variables*. Every read then answers `ai_disabled` and
  papers wait.
- **App kill switch:** set Remote Config `ai_enabled = false`. Phones stop
  calling the Worker once they fetch the new value (within about 6 hours).
- **Free quota per user:** `FREE_MONTHLY_QUOTA` in `wrangler.jsonc`, default 20.

### Step B7: Watch cost per paper

**Live log**, one JSON line per request:

```bash
npx wrangler tail --format pretty
```

**Average over the last 7 days, by model:**

```bash
npx wrangler d1 execute kagoj-quota --remote --command "
SELECT provider, model, COUNT(*) AS reads,
       ROUND(AVG(input_tokens)) AS avg_in, ROUND(AVG(output_tokens)) AS avg_out,
       ROUND(AVG(neurons), 2) AS avg_neurons,
       ROUND(SUM(est_usd) / COUNT(*) * 1000, 4) AS usd_per_1000_papers
FROM ai_requests
WHERE outcome = 'ok' AND created_at > (strftime('%s','now','-7 days') * 1000)
GROUP BY provider, model"
```

**Failures by type:**

```bash
npx wrangler d1 execute kagoj-quota --remote --command "
SELECT outcome, COUNT(*) FROM ai_requests
WHERE created_at > (strftime('%s','now','-1 day') * 1000) GROUP BY outcome"
```

Failed reads that reached the model also log their tokens and neurons, so
`SUM(neurons)` over all rows gives the true total spend.

### Step B8 (later): switch to Claude Haiku 5.5

1. Create an API key in the Claude Console (<https://platform.claude.com>) →
   **API keys**, and set a monthly spend limit there.
2. Run `npx wrangler secret put ANTHROPIC_API_KEY` and paste the key. Never put
   the key in the app, in `wrangler.jsonc` or in git.
3. In `wrangler.jsonc`, set `"AI_PROVIDER": "claude"`, then run `npm run deploy`.
4. Compare cost per paper with the Step B7 query. `est_usd` uses
   `CLAUDE_USD_PER_M_INPUT` and `CLAUDE_USD_PER_M_OUTPUT` (0.10 and 0.50 USD
   per 1M tokens).

To switch back, set `AI_PROVIDER` to `workers-ai` and deploy. The app needs no
update either way.

### Changing the model or prompt

- **Model:** change `WORKERS_AI_MODEL` (and its two `NEURONS_PER_M_*` rates
  from Cloudflare's pricing page) in `wrangler.jsonc`, then deploy. It must be a
  vision model.
- **Prompt or schema:** edit `worker/src/prompt.ts` and `worker/src/schema.ts`,
  bump `PROMPT_VERSION`, run `npm test`, then deploy. Every log row records the
  prompt version.

---

## Send back to Claude when done

- [ ] Steps A1–A4 done (say if any step looked different)
- [ ] The new `google-services.json` (after Step A2)
- [ ] Worker URL from Step B4, and the `/health` output
- [ ] Output of the Step B7 cost query after a few dummy papers
