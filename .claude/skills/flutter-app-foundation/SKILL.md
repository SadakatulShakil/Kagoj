---
name: flutter-app-foundation
description: 'Scaffold the standard foundation for a new Flutter mobile app the way these (RIMES / government-scale, Bangla-first) apps are built: GetX + feature-first clean architecture, universal theme + AnekBangla(bn)/Outfit(en) fonts from one place, flutter_screenutil, a resilient ApiClient (401 refresh, Accept-Language, offline guard), SharedPreferences + flutter_secure_storage prefs/auth, location permission flow with a GPS gate, push notifications (FCM) with correct heads-up notification channels, and auto in-app update from Play Store / App Store. Use this WHENEVER starting a new Flutter app OR adding any of these common foundations — location permission, notification permission, notification channel creation, push notification, universal theme/font, screen utils (flutter_screenutil), API client, GetX bootstrapping, feature-first/clean architecture, or in-app update — even if the user names only one of them. It lands the perfect base flow so feature work can follow.'
---

# Flutter App Foundation

The reusable base every new app in this family needs, extracted from a shipped
app. Set these up first (in the order below); then build features on top.

**Covered subsystems** (each has a reference file under `references/`):
1. Project architecture + folder structure (feature-first + GetX)
2. Dependencies (exact, version-pinned) — `references/pubspec.md`
3. App bootstrap: `main.dart` critical vs deferred init — `references/bootstrap.md`
4. Universal theme + fonts (one knob) — `references/theme_fonts.md`
5. flutter_screenutil rules — `references/theme_fonts.md`
6. ApiClient + endpoints + NetworkController — `references/api_client.md`
7. Prefs + auth (SharedPreferences + secure tokens, 401 refresh) — `references/prefs_auth.md`
8. Location permission flow + GPS gate — `references/location.md`
9. Push notifications + channels (the "Miscellaneous" fix) + FCM token sync — `references/notifications.md`
10. Auto in-app update (Play Store + App Store) + splash gate — `references/in_app_update.md`
11. Android/iOS platform config (manifest/plist) — `references/platform_config.md`
12. Feature template (binding/controller/page/data/model) — `references/feature_template.md`

Read a reference file when you reach that step. Each contains working,
de-branded code templates (replace `your_app` with the Dart package name and the
`TODO` markers with the project's values).

---

## How to use this skill

If the user is **starting a new app**: run the whole setup order below.
If they're **adding one subsystem** to an existing app: jump to that section +
its reference file, but still honor the global rules (fonts one-place,
screenutil, Accept-Language, plan-first, no git).

**Working rules for this codebase family (always):**
- **Plan first.** For any multi-file change, print a short file-by-file plan and
  STOP for approval before editing.
- **Never run git** (no add/stage/commit/push). The user reviews and commits.
- **flutter_screenutil everywhere** in on-screen UI: `.w .h .r .sp`. The ONE
  exception: widgets rendered off-screen (e.g. `captureFromWidget` for PDFs) use
  fixed logical sizes — screenutil has no MediaQuery there.
- **Bangla-first.** Default locale `bn`; every API call sends `Accept-Language`;
  numbers/units localize on display.
- Finish with `flutter analyze` (+ `dart run build_runner build --delete-conflicting-outputs`
  if Floor/codegen is used) and fix what you introduced.

---

## Architecture & folder structure

GetX (state + DI + routing via bindings) + feature-first Clean Architecture.
Note the deliberate spelling `domen` (not `domain`) — keep it consistent.

```
lib/
├── main.dart                      # deferred-init bootstrap (see references/bootstrap.md)
├── core/
│   ├── network/                   # api_client.dart, api_endpoints.dart, network_controller.dart, network_exceptions.dart
│   ├── services/                  # user_pref_service, notification_service, firebase_service,
│   │                              #   fcm_sync_service, location_service, update_service, localization_string, notification_pref
│   ├── theme/                     # app_theme.dart, app_theme_colors.dart, app_fonts.dart, theme_controller.dart
│   └── utils/                     # force_update_dialog.dart, app_drawer.dart, shared widgets/helpers
├── database_helper/               # (optional) Floor: db_service.dart, database.dart, dao/, entity/
├── models/                        # shared models (UserModel, SavedLocation, etc.)
└── features/<feature>/
    ├── data/                      # repositories
    ├── domen/
    │   ├── binding/               # <Feature>Binding extends Bindings (lazyPut controller)
    │   └── controllers/           # <Feature>Controller extends GetxController
    ├── models/                    # feature-local models
    └── presentation/
        ├── pages/                 # <Feature>Page (StatelessWidget, reads controller via Get.find/put)
        └── widgets/
```

Each feature = `data / domen/{binding,controllers} / models / presentation/{pages,widgets}`.
See `references/feature_template.md` for copy-paste skeletons and routing.

---

## Setup order (do top-to-bottom for a new app)

1. **Dependencies** → add the block from `references/pubspec.md` (deps + the
   `fonts:` block + `assets:`); drop the font `.ttf` files into `assets/fonts/`.
   `flutter pub get`.
2. **Package id / app name** → `dart run rename setBundleId --value <id>` and
   `setAppName`; move the Kotlin `MainActivity` to the new package path.
3. **Firebase** → create the project, `flutterfire configure` (generates
   `core/utils/firebase_option.dart`), drop `google-services.json` /
   `GoogleService-Info.plist`.
4. **Theme + fonts** → `references/theme_fonts.md` (AppColors, AppFonts, AppTheme,
   ThemeController). This is the single source for colors + font.
5. **Prefs + auth** → `references/prefs_auth.md` (UserPrefService: init in `main`,
   secure tokens, profile, FCM-token field).
6. **ApiClient** → `references/api_client.md` (ApiClient, ApiEndpoints,
   NetworkController, NetworkExceptions).
7. **Bootstrap** → `references/bootstrap.md` (wire `main.dart`: critical path +
   `_deferredInit`, `ScreenUtilInit`, `GetMaterialApp` with the font `builder`).
8. **Notifications** → `references/notifications.md` (NotificationService channels,
   FirebaseService FCM wiring, FcmSyncService, the manifest meta-data fix).
9. **Location** → `references/location.md` (LocationService permission flow +
   the LocationGate used after auth).
10. **In-app update** → `references/in_app_update.md` (UpdateService +
    ForceUpdateDialog + the splash update-gate).
11. **Platform config** → `references/platform_config.md` (AndroidManifest
    permissions + FCM meta-data + cleartext-for-dev; iOS Info.plist usage strings).
12. **First feature** → `references/feature_template.md`.

---

## Subsystem quick-specs (full code in the reference files)

### Theme & fonts — one place to change everything
- `AppColors` (and optional `FigmaColors`) = all color tokens.
- `AppFonts.family` resolves by locale: `AnekBangla` for bn, `Outfit` for en — a
  single getter. `AppTheme.light/dark` set `fontFamily: AppFonts.family` **and**
  `textTheme`/`primaryTextTheme`/`dialogTheme`/`snackBarTheme` through it.
- `GetMaterialApp.builder` wraps every route in `DefaultTextStyle.merge(fontFamily:
  AppFonts.family)` so overlays/toasts that bypass the text theme still inherit it.
- To change the app font later: edit `AppFonts.banglaFamily/englishFamily` + the
  `pubspec` `family:` — nothing else. Cold-restart (bundled fonts don't hot-reload).

### flutter_screenutil
`ScreenUtilInit(designSize: Size(<figma w>, <figma h>), minTextAdapt: true)` wraps
`GetMaterialApp`. Use `.w/.h/.r/.sp` for all on-screen sizes. Never in off-screen
capture widgets.

### ApiClient (singleton)
- Sends `Content-Type/Accept` + `Accept-Language: Get.locale?.languageCode` on every call.
- Offline guard via `NetworkController` before each request.
- **401 on an authenticated request → single shared refresh-token call → retry
  once → else force-logout to LoginPage.** 403 (deactivated) → blocking dialog
  then logout. Large JSON decodes off-isolate via `compute`.
- `ensureValidToken()` proactively refreshes near expiry; call (unawaited) in `main`.

### Prefs + auth (UserPrefService, singleton)
- `init()` in `main` before `runApp`. SharedPreferences for app state (language,
  onboarded, logged-in, cached models, location), `flutter_secure_storage` for
  access/refresh tokens + expiry. Holds `fcmToken`, `lastSyncedFcmToken`,
  `updateProfile({... fcmToken})`, `clearSession()`, and the saved-location helpers
  (`isFollowingGPS`, `upsertGpsLocation`, `fetchLocationDetailsFromApi`).

### Location
- `LocationService.getLocation({isSilent})` runs the full state machine (service
  off → rationale → denied → deniedForever → settings) with localized dialogs,
  then last-known → high → medium accuracy fallback.
- A **LocationGate** page runs after auth: if a saved location exists → Home; else
  run the permission flow → Home, or manual picker. Permission is requested AFTER
  the onboarding rationale slide, not on cold start.

### Notifications (the heads-up / "Miscellaneous" fix)
- Create high-importance channels (`..._alert_channel` = `Importance.max`,
  `..._general_channel` = `Importance.high`) in `NotificationService` at startup.
- **CRITICAL:** add to `AndroidManifest` `<application>`:
  `com.google.firebase.messaging.default_notification_channel_id` = the general
  channel id. Without it, background/terminated FCM notification messages land on
  the system `fcm_fallback` ("Miscellaneous") channel → status-bar icon only, no
  banner. Channel importance is locked at first creation — bump the channel id
  (`_v2`) if you ever change importance.
- Foreground FCM is silent on Android → show manually via local notifications on
  the high channel. Background/terminated taps route via `onMessageOpenedApp` /
  `getInitialMessage`.
- **FCM token sync** (`FcmSyncService`): push the token to the backend via the
  profile-update API, guarded by `lastSyncedFcmToken`, from three triggers —
  after login/OTP, on app start while authed, and `onTokenRefresh`.

### In-app update
- `UpdateService.checkForUpdate()`: Android = Play Core In-App Update
  (`in_app_update`); iOS = iTunes lookup version compare. `performUpdate()`:
  Android immediate → flexible → open Play Store (last resort); iOS → App Store.
- Runs on the **splash** concurrently with Firebase init; if required, show
  `ForceUpdateDialog` / trigger the Play flow before proceeding.

---

## Hard-won gotchas (bake these in — don't rediscover)

- **Notification "Miscellaneous"/no banner** = missing `default_notification_channel_id`
  meta-data, a stale low-importance channel id, OR the backend payload sets a
  `channel_id` that doesn't exist. Fix: meta-data → general channel; bump id on
  importance change; backend sends matching/absent `channel_id`.
- **Fonts only on some screens** = text bypassing the theme (literal `fontFamily`,
  `GoogleFonts.`, a nested `Theme`, overlays). Funnel through `AppFonts.family` +
  the `GetMaterialApp.builder` default.
- **screenutil wrong / huge in PDFs or off-screen captures** = `.w/.sp` need an
  on-screen MediaQuery. Use fixed sizes there.
- **401 storms** = many concurrent requests each refreshing/logging out. Share one
  refresh future; guard logout with a bool.
- **GPS blocks first frame / asks too early** = request permission after onboarding,
  not on cold start; fetch GPS in deferred/post-frame, with last-known fast path.
- **http on device fails** = `localhost` only works on the host; emulator uses
  `10.0.2.2`, device uses LAN IP; Android needs `usesCleartextTraffic` (dev) for http.
- **Floor build errors** = run `dart run build_runner build --delete-conflicting-outputs`;
  `database.g.dart` is generated, never committed by hand.
