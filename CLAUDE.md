# Kagoj (কাগজ) — project memory for Claude Code

AI paper/document organizer for Bangladeshi smartphone users. The user snaps or
shares any paper (bill, ticket, NID, warranty, receipt, school notice, deed);
our AI proxy extracts structured data; the app creates reminders, keeps an encrypted
searchable vault, and answers questions about the user's papers.
Offline-first. **Minimal backend**: Firebase (Anonymous auth, Remote Config, Crashlytics),
one Cloudflare Worker AI proxy (`/worker`), and the user's Google Drive. Papers live on
the phone; the Worker never stores images.

- App name: Kagoj (কাগজ) · Package id: `com.xpresolab.kagoj` (final — do not rename) · Publisher: Xpreso Lab
- Android first; iOS must compile but purchase flows are tuned for Google Play.

## Working rules (always)
- Follow the `flutter-app-foundation` skill (GetX + feature-first; `domen` spelling;
  AnekBangla/Outfit via `AppFonts.family` only; flutter_screenutil `.w .h .r .sp`).
- **Plan first** for multi-file changes: print a file-by-file plan, wait for approval.
- **Never run git.** The user reviews and commits.
- Bangla-first: default locale `bn`, every string in both bn and en, Bangla numerals on display.
- After each phase: `flutter analyze` (zero issues), `dart run build_runner build
  --delete-conflicting-outputs` when codegen changed, `flutter test`.
- Use `flutter pub add <pkg>` so versions resolve to current compatible releases.

## Adaptations of the foundation skill
| Skill subsystem | Kagoj |
|---|---|
| ApiClient (REST/401) | Replace with `AiClient` (`lib/core/ai/`); implementation `WorkerAiProvider` POSTs to the Worker with the Firebase ID token (401 → one forced refresh) and maps Worker error codes to `AppException`s. The model is chosen server-side |
| Prefs + auth | Keep `UserPrefService`. Firebase **Anonymous** auth by default; Google Sign-In only when user enables Drive sync |
| Notifications | **Local only** (reminders). Keep channels + manifest meta-data fix. No FCM in v1 |
| Location | Skip |
| In-app update + splash gate | Keep |
| Floor DB | Replace with **Drift + SQLCipher** (encrypted; FTS5 for search). Key in flutter_secure_storage |

## Architecture rules
- Global error capture: `runZonedGuarded`, `FlutterError.onError`,
  `PlatformDispatcher.instance.onError` → Crashlytics. `AppException` hierarchy + `Result<T>`.
- Every screen has loading / empty / error / offline states (shared widgets in `core/`).
- Responsive: screenutil for phones; breakpoints for tablets/foldables
  (max content width, two-pane on wide screens); test small (360dp) and large.
- Capture is never blocked by network: save locally first, then queue for AI.

## Build order (phases)
1. **core/**: theme, fonts, ResponsiveLayout, errors/Result, network controller, update service, shared state widgets
2. **database/**: tables `papers`, `paper_fields`, `reminders`, `ai_jobs`, `quota_ledger` + FTS index
3. **splash + onboarding**: update gate, language choice, privacy promise, notification-permission rationale
4. **capture**: camera (ML Kit document scanner on Android), gallery, PDF, receive share intents (WhatsApp/gallery; Android only for now, iOS Share Extension deferred); store 2048px JPEG q85 for viewing → save → enqueue. The ~1024px / ~150 KB copy for AI is made at send time by `AiImagePreparer` (PDF → page 1 rendered)
5. **ai_queue** ✅: `AiClient`/`WorkerAiProvider`/`AiImagePreparer`, `/worker`, and
   `features/ai_queue/` (processor, runner, WorkManager, `AiQueueService`) —
   rules in "AI queue" below
6. **vault (home)** ✅: grid/list (saved in prefs), chips (All · Favourites · types with
   counts), debounced FTS search via `PapersDao.watchSearch` (live, so AI reads show up);
   "no results" ≠ "empty vault". Tap → `/paper/:id`
7. **paper_detail** ✅: `PaperDetailView(paperId)` (route `/paper/:id`, `?edit=1` opens the
   form; also the vault's right pane ≥ 840dp). Controller registered per paper with
   `tag: paperId`. Zoom viewer `/paper/:id/view` (images: InteractiveViewer; PDF: pdfx).
   Edit form → `PapersDao.applyUserEdits` (only changed/new fields become `isUserEdited`;
   saving a `failed` paper cancels its job). Reminder sheet saves `source = user` (an edited
   AI reminder survives re-reads). Delete = `softDelete` + remove the paper's files
8. **reminders** ✅: `ReminderScheduler.sync()` (`features/reminders/data/`) reconciles the
   DB with the OS's pending notifications (payload = reminder/paper id + signature of time,
   repeat, text, language): soonest 60 only (iOS cap 64), inexact alarms (no exact-alarm
   permission), monthly/yearly repeat OS-side. UI isolate: `ReminderNotificationService`
   syncs on any reminders/papers change (debounced), resume and language change; taps open
   the paper after `markReady` (vault `onReady`). WorkManager syncs after a drain with done
   jobs. Reboot/app update: the plugin's boot receiver. `/reminders` = upcoming list
   (Overdue / Today / Next 7 days / Later). Notification text uses `AppTranslations.text`
   (no GetX in the background isolate)
9. **ask** ✅: `/ask` (vault app bar). `AskQueryParser` (keyword rules, bn + en, nukta-safe,
   periods, cross-script provider synonyms) → `LocalAnswerer` (due / amount / total /
   upcoming / number / find from fields, reminders, `amountPoisha`, `documentDate`; null =
   can't answer). Only then a "Ask AI" button — never automatic — with a one-time consent
   sheet (`UserPrefService.askAiConsent`). `AskContextBuilder` sends ≤ 8 papers as text
   (no images/files/OCR, prescriptions never, ID-like values masked to the last 4, ≤ 12 KB)
   to Worker `/v1/ask`. Reply bubble id = Worker `requestId` (retry counted once). Chat is
   session-only (no table, nothing to sync)
10. **premium** ✅ (setup: `docs/premium_setup.md`): `in_app_purchase` subs
    `kagoj_premium_monthly` / `kagoj_premium_yearly` (suggested ৳99 / ৳799; the app shows
    store prices). `lib/core/premium/`: `StoreGateway` (fake in tests), `PremiumApi`
    (`WorkerAiProvider.call(..., requireAi: false)` — works while AI is off) and
    `PremiumService` (cache in prefs; purchase → Worker verify → **only then**
    `completePurchase`; invalid = never acknowledged; offline = `premiumVerifyPending` →
    silent restore on next start; re-check within 2 days of expiry; upgrade →
    `releaseWaitingQuota` + `kick`). `/premium` page; upsell only for `quota_user` waits
    (`AiJobsDao.watchUserQuotaWaiting`: vault banner + sheet once a month) and the Ask
    quota error — never for `quota_service`. Remote Config `premium_enabled` hides offers.
    Worker: `/v1/premium/verify` (Play `subscriptionsv2.get` with service account secret
    `PLAY_SERVICE_ACCOUNT_JSON`; entitled = ACTIVE / IN_GRACE_PERIOD / CANCELED until
    expiry; token moves to the newest uid) and `/v1/premium/status`; D1 `play_purchases` +
    `entitlements` (migration `0004_premium.sql`); premium fair use
    `PREMIUM_MONTHLY_READS` / `PREMIUM_MONTHLY_ASKS` = 300. iOS: compiles, "coming soon"
11. **sync**: encrypted backup to Google Drive appDataFolder (`drive.appdata` scope), restore, per-record merge by `updatedAt`
12. **settings** ✅: `/settings` (vault app bar ⚙️, last icon): language, theme, app lock,
    Premium row, notification status, "Ask AI" consent, export, delete all, privacy
    (`/privacy`, in-app policy in bn + en; Remote Config `privacy_policy_url` links a web
    copy), licenses, version. **App lock** (`lib/core/security/`): `AppLockService` (UI
    isolate, registered before `runApp`), PIN 4–6 digits as PBKDF2-SHA256 in secure
    storage (`PinHasher`, off the UI isolate), optional `local_auth` biometrics
    (`BiometricGateway`; `biometricOnly`, PIN is the fallback), lock at launch and after
    0/30/60/300 s away; 5 wrong PINs → 30 s wait, doubling (max 1 h), persisted. `LockGate`
    in `KagojApp.builder` covers every route; it sits above the Navigator, so **no
    Tooltip/TextField/Overlay widgets on the lock screen**. Back while locked leaves the app.
    Android `FLAG_SECURE` via `MainActivity` channel `kagoj/secure_window` while on.
    Camera/pickers/share go through `AppLockService.away()` so returning doesn't lock.
    No PIN recovery (clear app data). Android: `MainActivity` is a
    `FlutterFragmentActivity`, window themes are AppCompat (+ `androidx.appcompat`), else
    `local_auth` crashes on Android ≤ 8. **Export** (`ExportService`): one unencrypted ZIP
    (README, `papers.csv` with BOM + formula-injection guard, `papers.json`, original files,
    no thumbs) shared via `share_plus`; old ZIPs removed on the next export. **Delete all**
    (`DataWipeService`): DB emptied *in place* (`secure_delete` + `VACUUM`; not closed — the
    app holds it), paper files, exports, PIN, prefs, then hooks (lock, theme, reminder sync,
    premium re-check) → onboarding. Keeps the Firebase anonymous uid (quota + Premium)
13. Platform config, Remote Config template, unit tests (parser, quota, queue, merge)
14. `SETUP_GUIDE.md` (start from `docs/firebase_setup_phase5.md`): Firebase project,
    Remote Config, Cloudflare Worker + D1 + Workers AI plan + spend alerts, Play Console
    subscription products, license testers, purchase testing

## AI queue (phase 5)
- `AiJobProcessor` handles one job; `AiQueueRunner.drain()` loops it (one drain per isolate).
  Both are pure Dart and shared by the UI isolate (`AiQueueService`) and the WorkManager
  isolate (`background_entry.dart`, Android only; iOS drains while the app is open).
- Two isolates = two SQLite connections: jobs are taken with `AiJobsDao.claimNext()` (UPDATE
  … WHERE status = pending), `resetStaleProcessing` only touches jobs idle ≥ 3 min,
  `busy_timeout` is 5 s, and the UI calls `markTablesUpdated` on resume (drift streams don't
  see the other isolate's writes). The background opens the DB with `allowNewKey: false` —
  never create a key (and move the DB aside) outside the UI isolate.
- Outcomes: success → `applyAiRead` (type only if `other`, title only if empty, amount/date
  only if unset, user-edited fields win) + `replaceAiReminders` (3 days before at 09:00,
  past dates skipped, user reminders untouched) + local quota ledger → `done`.
  `quota_user` → this and all pending jobs `waitingQuota` until `retryAt`; `quota_service` →
  this job until `retryAt` (or +1 h); offline / AI off → `defer` (no attempt used);
  network/auth/invalid JSON → backoff 30 s…6 h, `failed` after 6 attempts; safety /
  rejected / missing file → `failed` at once. Due `waitingQuota` jobs are released at the
  start of every drain; upgrade (phase 10) calls `releaseWaitingQuota()`.
- `failed` papers show "Try again" (`AiQueueService.retry`) and "Fill in yourself" (opens the
  paper's edit form; saving `cancel`s the job → `ai_status = none`).
- Build pins: Kotlin plugin 2.3.21 (firebase-auth 25 ships Kotlin 2.4 metadata), jvmTarget in
  `kotlin { compilerOptions }`; `workmanager_android` 0.9.2 + `workmanager_platform_interface`
  0.9.3 pinned for Flutter 3.35 — unpin with a Flutter ≥ 3.38 upgrade (workmanager 0.10.x).
  `connectivity_plus` < 7.3.2 for the same reason: 7.3.2+ needs dbus 0.8, which only
  flutter_local_notifications 21+ (Dart 3.10) accepts. Android needs core-library desugaring.

## AI + cost rules
- **All AI goes through the Cloudflare Worker** (`/worker`, TypeScript + Wrangler). The app
  never holds a model API key and never sends prompt text. `read_paper` (`/v1/read`) sends
  `paperId`, `locale` and base64 image(s); `ask` (`/v1/ask`) sends `requestId`, `locale`,
  the user's question and a text summary of ≤ 8 papers (see phase 9). Prompts, JSON
  schemas, model and quotas live in the Worker; bump `PROMPT_VERSION` /
  `ASK_PROMPT_VERSION` in `worker/src/prompt.ts` when they change.
- Worker request flow: verify Firebase ID token (Google JWKS, `aud`/`iss` = `kagoj-64762`)
  → `AI_ENABLED` → validate body → reserve a quota slot in D1 → provider → validate result →
  log usage. The slot is held unconfirmed while the model runs and confirmed on success;
  a failed read releases it, and a hold left by a cancelled request (app timed out) stops
  counting after 2 min (`QUOTA_HOLD_MS`). Re-reading a counted paper is free. Workers AI
  runs with `enable_thinking: false` (Gemma 4 otherwise spends the whole output budget
  reasoning). App `ai_timeout_seconds` = 90, kept below the hold.
- Provider switch: `AI_PROVIDER` var — `workers-ai` (default; `WORKERS_AI_MODEL`, currently
  `@cf/google/gemma-4-26b-a4b-it`, schema in the prompt) or `claude` (`claude-haiku-5-5`,
  structured output, `ANTHROPIC_API_KEY` as a wrangler secret). Both validate with the same
  zod schema (`worker/src/schema.ts`); enum values mirror `lib/database/enums.dart`.
- Error contract (`worker/src/errors.ts` ↔ `WorkerAiProvider.mapError`): `unauthenticated`
  401 → `AuthException`; `quota_user` 429 / `quota_service` 503 (incl. the Workers AI daily
  free neuron limit) → `QuotaExceededException` (+`retryAt`) = "AI reading waiting";
  `ai_disabled` → `AiDisabledException`; `safety_blocked` → `AiSafetyBlockedException`;
  `invalid_ai_response` → `InvalidAiResponseException`; `purchase_invalid` 402 →
  `PurchaseInvalidException`; `bad_request`/`too_large` →
  `ValidationException('error.ai_rejected')`; anything else → `NetworkException`.
  Change both sides together.
- Cost: every request is logged (Workers Logs line + D1 `ai_requests`: tokens, neurons,
  est. USD, outcome). Send one page by default (`MAX_IMAGES`), ~1024px, ~150 KB.
- Privacy: the Worker stores no images. Only use providers that don't train on API inputs.
- Free plan: 20 AI-read papers/month (Worker `FREE_MONTHLY_QUOTA`, Asia/Dhaka month).
  Over limit → paper saved and searchable, marked "AI reading waiting", processed on the 1st
  or immediately after upgrade. User's own data is never behind the paywall.
- Ask quota: 30 AI questions/month (`FREE_MONTHLY_ASKS`, D1 `ask_usage`, same hold/confirm
  as reads via `QuotaStore(db, ASK_QUOTA)`), separate from paper reads; premium unlimited.
  Exhausted → `quota_user` 429 + `retryAt`. Local answers are always free and offline.
  `ai_requests.task` tells reads and asks apart (migration `0003_ask.sql`).
- Remote Config (app): `ai_enabled`, `ai_proxy_url`, `ai_image_long_side`,
  `ai_image_target_kb`, `ai_timeout_seconds`, `free_monthly_quota` (display only),
  `ask_ai_enabled`, `free_monthly_asks` (display only), `premium_enabled`, `min_supported_version`. Worker vars in `worker/wrangler.jsonc`.
- Worker checks: `cd worker && npm run typecheck && npm test` (plain vitest; D1 via
  wrangler's local platform proxy). Never deploy from Claude — the user runs `wrangler deploy`.
- Prescriptions: store/find only, no medical interpretation. App rated 18+.
