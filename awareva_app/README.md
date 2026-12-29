# awareva_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Google Maps Configuration (Android)

The Android Maps SDK reads the API key from the `MAPS_API_KEY` manifest placeholder configured in `android/app/build.gradle.kts` and `android/app/src/main/AndroidManifest.xml`. **Never commit API keys to source control.**

1. In Google Cloud Console, enable **Maps SDK for Android** and **Places API (New)**, then create an API key.
2. Restrict the key to **Android apps** using package name `com.example.awareva_app` and your signing certificate's SHA-1 fingerprint, and restrict its API scope to **Maps SDK for Android**.
3. Add the key locally in the gitignored `android/local.properties` file (or pass it via the `MAPS_API_KEY` environment variable):
   ```properties
   MAPS_API_KEY=your_restricted_android_maps_api_key
   ```
4. Pass `--dart-define=MAPS_API_KEY=your_restricted_android_maps_api_key` when running/building if you also want the Dart UI to detect the key at compile time.
