# Kagoj (কাগজ) — project memory for Claude Code

AI paper/document organizer for Bangladeshi smartphone users. The user snaps or
shares any paper (bill, ticket, NID, warranty, receipt, school notice, deed);
Gemini extracts structured data; the app creates reminders, keeps an encrypted
searchable vault, and answers questions about the user's papers.
Offline-first. **No own backend** — Firebase + the user's Google Drive only.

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
| ApiClient (REST/401) | Replace with `AiClient` around `firebase_ai`: maps offline / 429 quota / safety block / invalid JSON; primary + fallback model names from Remote Config |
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
4. **capture**: camera, gallery, PDF, receive share intents (WhatsApp/gallery); compress (~1024px) → save → enqueue
5. **ai_queue**: worker on connectivity change + WorkManager; exponential backoff; states
   `pending → processing → done | failed | waitingQuota`; strict JSON schema validation;
   on failure keep paper + offer manual entry
6. **vault (home)**: grid/list, filter by type, search
7. **paper_detail**: zoomable viewer, editable fields, per-paper reminders
8. **reminders**: upcoming list; reschedule after reboot
9. **ask**: answer from local DB first (offline); Gemini only when local data can't answer
10. **premium**: `in_app_purchase` subs (monthly/yearly), paywall at 21st paper/month,
    restore purchases; monthly counter in Firestore (increment-only security rules)
11. **sync**: encrypted backup to Google Drive appDataFolder (`drive.appdata` scope), restore, per-record merge by `updatedAt`
12. **settings**: language, theme, app lock (biometric/PIN), export, delete-all-data, privacy policy
13. Platform config, `firestore.rules`, Remote Config template, unit tests (parser, quota, queue, merge)
14. `SETUP_GUIDE.md`: Firebase project, AI Logic + App Check (Play Integrity), Remote Config,
    Cloud Billing + Gemini spend cap + budget alerts, Play Console subscription products,
    license testers, purchase testing

## AI + cost rules
- Model: Gemini Flash-Lite via Firebase AI Logic (Gemini Developer API), name in Remote Config.
- **Paid tier only for real user data** — free-tier inputs may be used to improve Google
  products; use free tier only with dummy documents during development.
- Force JSON output, set `maxOutputTokens`, downscale images before sending.
- Free plan: 20 AI-read papers/month. Over limit → paper saved and searchable,
  marked "AI reading waiting", processed on the 1st or immediately after upgrade.
  User's own data is never behind the paywall.
- Remote Config kill switch: `ai_enabled`, `free_monthly_quota`, `ai_model_primary`, `ai_model_fallback`.
- Prescriptions: store/find only, no medical interpretation. App rated 18+ (Gemini API terms).
