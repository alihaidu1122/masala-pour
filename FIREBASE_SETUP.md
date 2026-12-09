# Firebase setup

Project: **masala-pour-game**  
Package / Bundle ID: **com.masalapour.app**

Config files already in the repo:

- Android: `android/app/google-services.json`
- iOS: `ios/Runner/GoogleService-Info.plist` (included in Runner target)

## Analytics & Crashlytics (in app)

Implemented in code:

- `FirebaseBootstrap.ensureInitialized()` in `lib/main.dart`
- `ErrorReporter` → Firebase Crashlytics (Flutter + zone errors, non-fatals)
- `AnalyticsService` → Firebase Analytics gameplay events
- Android Gradle: `com.google.gms.google-services` + `com.google.firebase.crashlytics`

### Console steps you must do once

1. Firebase Console → **masala-pour-game** → **Crashlytics** → enable for Android/iOS apps if prompted.
2. Confirm **Analytics** is enabled for those apps.
3. On a device/simulator debug build: Settings → **Test Crashlytics crash**, relaunch, wait a few minutes, check Crashlytics.
4. Analytics DebugView (Android):
   `adb shell setprop debug.firebase.analytics.app com.masalapour.app`

### Optional FlutterFire regenerate

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=masala-pour-game \
  --platforms=android,ios \
  --android-package-name=com.masalapour.app \
  --ios-bundle-id=com.masalapour.app
```

Remote Config is **not** required for Phase 1 (local defaults remain). Future keys:

| Key | Default |
| --- | --- |
| `interstitial_start_level` | 10 |
| `interstitial_every_n_levels` | 3 |
| `interstitial_min_seconds` | 90 |
| `free_undos_per_level` | 3 |

## Cloud backup (anonymous login + Firestore)

The app backs up each player's save to `players/{key}` in Firestore, where
`key` is a SHA-256 hash of a phone id that survives uninstall/reinstall
(Android `ANDROID_ID`; on iOS a random id kept in the Keychain). Code:
`lib/core/cloud/cloud_save_service.dart`, merge rules in `save_merge.dart`.

One-time console setup (project **masala-pour-game**):

1. Authentication → Get started → Sign-in method → enable **Anonymous**.
2. Firestore Database → Create database → production mode → pick a region
   near your players.
3. Firestore → Rules → paste the contents of `firestore.rules` → Publish.

Until steps 1–2 are done the app logs a cloud-save failure and plays offline.

Play Console → Data safety: declare **Device or other IDs** and **App activity
(game progress)**, collected for **App functionality**, not shared.
