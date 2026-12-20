# platform_config.md — AndroidManifest + iOS Info.plist

## AndroidManifest.xml
Permissions (above `<application>`):
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.VIBRATE"/>
<uses-permission android:name="android.permission.WAKE_LOCK"/>
<uses-permission android:name="com.google.android.c2dm.permission.RECEIVE"/>
<uses-permission android:name="android.permission.CAMERA"/>   <!-- if image_picker camera -->
```

`<application ...>` — DEV ONLY cleartext (remove/scope for release), and the
**critical FCM notification meta-data**:
```xml
<application
    android:label="Your App"
    android:icon="@mipmap/ic_launcher"
    android:usesCleartextTraffic="true">   <!-- DEV: allows http:// to local backend; scope or remove in prod -->

    <!-- Routes system-posted (background/terminated) FCM notifications to a
         high-importance channel → heads-up banner. WITHOUT this they fall back
         to the "Miscellaneous" channel (icon only, no banner). The value MUST
         match a channel created in NotificationService._createChannels(). -->
    <meta-data
        android:name="com.google.firebase.messaging.default_notification_channel_id"
        android:value="your_app_general_channel" />
    <meta-data
        android:name="com.google.firebase.messaging.default_notification_icon"
        android:resource="@drawable/ic_stat_notify" />  <!-- monochrome; NOT ic_launcher -->

    <!-- FirebaseMessagingService is contributed by the plugin; no manual <service> needed
         for standard FCM. Do NOT add zonedSchedule alarm receivers unless you actually
         schedule local notifications. -->
</application>
```
- Build config: `applicationId`/`namespace` = your package id; `minSdk` 21+
  (flutter_local_notifications 19 + firebase). If you add `coreLibraryDesugaring`
  needs (flutter_local_notifications), enable `isCoreLibraryDesugaringEnabled = true`
  in `compileOptions` + `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")`.
- Generate `ic_stat_notify` (white + transparent silhouette) at all densities.

## iOS Info.plist
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>আপনার এলাকার সঠিক তথ্য দেখাতে অবস্থান প্রয়োজন। / We use your location to show accurate local info.</string>

<!-- camera / photo library, if image_picker -->
<key>NSCameraUsageDescription</key>
<string>ছবি তুলতে ক্যামেরা প্রয়োজন। / Camera is used to take photos.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>ছবি নির্বাচন করতে গ্যালারি প্রয়োজন। / Photo library is used to pick images.</string>

<!-- DEV only: allow http to the local backend; scope to the host, remove for prod -->
<key>NSAppTransportSecurity</key>
<dict><key>NSAllowsArbitraryLoads</key><true/></dict>
```
- Push: enable Push Notifications + Background Modes (Remote notifications) in
  Xcode capabilities; add the APNs key in Firebase. `firebase_messaging` needs the
  APNs token before `getToken()` on iOS (handled in `_refreshToken`).

## Native method channel (optional — only if boosting alarm volume for alerts)
If you force alert audibility, add a `MethodChannel('bd.gov.x.app/alert_audio')`
handler in `MainActivity` that raises the alarm stream volume. Skip unless needed.
