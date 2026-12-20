# location.md — location permission flow + GPS gate

`geolocator`-based. Full permission state machine with localized dialogs, a
fast-path (last-known → high → medium accuracy), and a **LocationGate** that runs
after auth. Permission is requested AFTER onboarding's rationale slide — never on
cold start.

## `core/services/location_service.dart` (essentials)
```dart
class LocationService {
  Future<bool> isLocationServiceEnabled() => Geolocator.isLocationServiceEnabled();
  Future<bool> isPermissionGranted() async {
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.whileInUse || p == LocationPermission.always;
  }

  /// Full fetch with UX dialogs. [isSilent]=true → no dialogs (background sync).
  Future<bool> getLocation({
    required VoidCallback onSettingsOpened, int timeoutSeconds = 10, bool isSilent = false,
  }) async {
    try {
      final pos = await _getCurrentLocation(isSilent: isSilent);
      if (pos == null) return false;
      final fetched = await UserPrefService()
          .fetchLocationDetailsFromApi(lat: pos.latitude, lon: pos.longitude)
          .timeout(Duration(seconds: timeoutSeconds), onTimeout: () => null);
      if (fetched == null) return false;
      await UserPrefService().upsertGpsLocation(fetched, makeCurrent: UserPrefService().isFollowingGPS);
      return true;
    } catch (_) { return false; }
  }

  Future<Position?> _getCurrentLocation({bool isSilent = false}) async {
    final isBn = Get.locale?.languageCode == 'bn';

    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!isSilent) await _showServiceDisabledDialog(isBn);   // → openLocationSettings()
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.deniedForever) {
      if (!isSilent) await _showPermanentlyDeniedDialog(isBn); // → openAppSettings()
      return null;
    }
    if (permission == LocationPermission.denied) {
      if (isSilent) return null;
      if (await _showRationaleDialog(isBn) != true) return null;
      permission = await Geolocator.requestPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        if (permission == LocationPermission.deniedForever) await _showPermanentlyDeniedDialog(isBn);
        return null;
      }
    }

    // Fast path: OS cached fix, then fresh high, then medium accuracy.
    try {
      final last = await Geolocator.getLastKnownPosition().timeout(const Duration(seconds: 3), onTimeout: () => null);
      if (last != null) return last;
    } catch (_) {}
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      ).timeout(const Duration(seconds: 8));
    } catch (_) {}
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 5));
    } catch (_) { return null; }
  }

  // Three dialogs — all PopScope(canPop:false), barrierDismissible:false, localized
  // (isBn ? bn : en), using AppFonts.style + screenutil (.r/.sp/.w):
  //   _showRationaleDialog  → Allow / Not Now           (before first request)
  //   _showServiceDisabledDialog → Open Settings (Geolocator.openLocationSettings)
  //   _showPermanentlyDeniedDialog → App Settings (Geolocator.openAppSettings)
}
```

## LocationGate (runs after auth, before Home)
A small page/controller that, on open:
1. If `UserPrefService().getLat()` is non-empty → go Home.
2. Else run `LocationService().getLocation(isSilent:false)`:
   - success → Home
   - failure / "search manually" → the manual location picker, then Home.

The splash routes: `!hasOnboarded → Onboarding`; else `!isLoggedIn → LocationGate(login)`;
else `LocationGate → Home`. After OTP verify success, also go through the gate.

## Background GPS refresh (optional, from HomeController)
- `WidgetsBindingObserver`; on resume, if `isFollowingGPS` and (>30 min since last
  fetch OR moved ≥5 km via a low-accuracy check) → silent `getLocation(isSilent:true)`
  → reload weather. If a custom location is active, silently update the GPS list
  entry only; never override the user's pick.

## Permissions
AndroidManifest: `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`.
iOS Info.plist: `NSLocationWhenInUseUsageDescription` (bn+en friendly string).
