# pubspec.md — dependencies, fonts, assets

Version-pinned deps proven together for this foundation. Trim what a given app
doesn't use (e.g. `floor`/`sqflite` if no offline DB; `fl_chart` if no charts).

```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8

  # State / DI / routing
  get: ^4.6.6
  flutter_screenutil: ^5.9.3

  # Storage
  shared_preferences: ^2.5.5
  flutter_secure_storage: ^9.0.0
  floor: ^1.5.0            # optional offline DB
  sqflite: ^2.4.1          # floor peer

  # Network
  http: ^1.2.2
  http_parser: ^4.1.2      # multipart (profile picture upload)
  connectivity_plus: ^7.0.0

  # Firebase + notifications
  firebase_core: ^4.10.0
  firebase_messaging: ^16.3.0
  firebase_app_check: ^0.4.1
  flutter_local_notifications: ^19.2.1
  timezone: ^0.10.0
  permission_handler: ^12.0.1

  # Location
  geolocator: ^14.0.2

  # UI / media
  flutter_svg: ^2.2.0
  lottie: ^3.3.1
  fl_chart: ^0.71.0
  image_picker: ^1.1.2
  file_picker: ^10.2.0
  flutter_image_compress: ^2.5.1
  mime: ^2.1.0

  # Platform / misc
  url_launcher: ^6.2.5
  package_info_plus: ^9.0.0
  in_app_update: ^4.2.5        # Android Play Core in-app update
  intl: ^0.18.1
  flutter_native_splash: ^2.4.7

  # PDF (only if the app generates PDFs; Bangla PDFs must be rasterized — see note)
  pdf: ^3.12.0
  printing: ^5.14.3
  pdfx: ^2.11.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0
  floor_generator: ^1.5.0      # if using floor
  build_runner: ^2.4.6
  rename: ^3.1.0               # package-id / app-name renaming

flutter:
  uses-material-design: true
  assets:
    - assets/images/
    - assets/icons/
    - assets/json/
  fonts:
    - family: AnekBangla      # bn — bundle the 4 weights
      fonts:
        - asset: assets/fonts/AnekBangla-Regular.ttf
        - asset: assets/fonts/AnekBangla-Medium.ttf
          weight: 500
        - asset: assets/fonts/AnekBangla-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/AnekBangla-Bold.ttf
          weight: 700
    - family: Outfit          # en
      fonts:
        - asset: assets/fonts/Outfit-Regular.ttf
        - asset: assets/fonts/Outfit-Medium.ttf
          weight: 500
        - asset: assets/fonts/Outfit-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/Outfit-Bold.ttf
          weight: 700
```

Notes:
- Weight mapping: `w500→Medium`, `w600→SemiBold`, `w700→Bold`, else Regular — so
  `AppFonts.style(fontWeight: FontWeight.w600)` picks the right file automatically.
- After adding/enabling fonts, **cold restart** (not hot reload).
- **Bangla PDF:** the `pdf` package does NOT shape Bengali conjuncts. Render the
  Flutter widget and embed it as an image (add `screenshot: ^3.0.0`); do not use
  `pw.Text` for Bangla.
- `flutter_html` 3.0.0 may need `dependency_overrides: { html: 0.15.6 }`.
