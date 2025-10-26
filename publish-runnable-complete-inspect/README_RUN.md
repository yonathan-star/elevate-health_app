Running the app locally (short guide)

Goal: let contributors clone the repo and run the app locally with minimal friction.

Prerequisites
- Flutter SDK installed and on PATH (version used by project; run `flutter --version`)
- Android SDK (Android Studio) or Xcode (macOS) for device/emulator builds
- Optional: an Android emulator or a physical device connected

Firebase config
- This project uses Firebase (Auth, Firestore, Notifications).
- Add your Firebase config files to run the app locally:
  - Android: place your `google-services.json` into `android/app/`
  - iOS: place `GoogleService-Info.plist` into `ios/Runner/`
- Note: these files are project-specific. They are not secrets but contain project identifiers.

Quick steps
1) Clone the repo and open `my-project` as the Flutter project.
2) From the project root (my-project), fetch packages:

```powershell
cd c:\path\to\repo\my-project
flutter pub get
```

3) (Optional) If you added Firebase files for Android, make sure `android/local.properties` has your Android SDK path (Android Studio normally sets this).
4) Run the app on an attached device or emulator:

```powershell
flutter run -d <device-id>
```

Common issues & tips
- If you see build errors about missing `google-services.json` or Firebase config, add the file as described above or use a test Firebase project.
- On Android 13+ request notification permission at runtime or enable it in system settings for testing notifications.
- If you don't want to commit your Firebase files to the public repo, create them locally and add `android/app/google-services.json` and `ios/Runner/GoogleService-Info.plist` to your local `.gitignore`.

Developer notes
- For contributors: do not commit model weights or large data folders (e.g., `food41-002/`), they are excluded from recommended `.gitignore`.
- To run tests (if present):

```powershell
flutter test
```

If you'd like, I can:
- Add a short CI workflow (GitHub Actions) to run `flutter analyze` and `flutter test` on push.
- Create sample `google-services.json` placeholders and setup instructions for contributors.
