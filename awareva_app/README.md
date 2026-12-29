# RemindMeThere (`awareva_app`)

## APP NAME
**RemindMeThere**

## DESCRIPTION
RemindMeThere is a cross-platform Flutter mobile application for location-aware and time-based personal productivity. It combines interactive Google Maps, live GPS tracking, Android geofencing, local notifications, recurring schedules, and secure reminder sharing into a cohesive blue-violet Material 3 experience that works offline and syncs with Firebase when configured.

## 5 FEATURES
1. **Authentication & Secure Session Persistence**: Email/password login, registration, password recovery, and encrypted session storage (`flutter_secure_storage`) with automatic routing to the dashboard or login screen.
2. **Location-Aware Reminders & Android Geofencing**: Attach saved places with adjustable geofence radii (`50 m`–`2000 m`), choose arrival or departure triggers, and receive native background/closed-app alerts via Android `GeofencingClient`.
3. **Interactive Google Maps & Place Search**: Live device GPS positioning (`geolocator`), Google Places API (New) autocomplete suggestions, reverse-geocoded addresses, draggable map pins, and saved places management.
4. **Recurring Reminders, Organization & Calendar**: One-time, daily, weekly, monthly, and custom day-interval repeats with pause/resume/cancel controls, built-in (`Shopping`, `College`, `Work`, `Personal`) and custom categories, priority levels, search/sort/filters, and a monthly calendar view.
5. **Dashboard Insights, Sharing & Profile Settings**: Real-time reminder counts and accessible weekly/monthly charts, secure owner-controlled reminder sharing (`firestore.rules`), and persisted light/dark theme, notification, and location preferences.

## SEQUENCE OF CODING
1. `chore: audit project` — Inspected Flutter project structure, dependencies, and Android Gradle setup.
2. `feat: add new branding` — Created the RemindMeThere logo, Android launcher icons, splash screen, and blue-violet palette.
3. `feat: add design system` — Built design tokens (`AppSpacing`, `AppRadii`, `AppBreakpoints`), accessible light/dark themes, `AppCard`, `ResponsiveContainer`, and loading/empty/error states.
4. `feat: improve startup` — Added branded `SplashScreen` and safe service initialization with retry recovery.
5. `feat: add authentication` — Built login and registration screens with validation and Firebase Auth integration.
6. `feat: persist sessions` — Added encrypted session persistence and auth-gated launch routing.
7. `feat: add password recovery` — Added `ForgotPasswordScreen` with Firebase password reset and error handling.
8. `feat: build dashboard` — Built `DashboardScreen` with greeting, summary cards, quick actions, and saved reminders.
9. `feat: add navigation` — Added 5-tab `NavigationBar` (`Dashboard`, `Reminders`, `Map`, `Shared`, `Profile`) with `IndexedStack` and Android back handling.
10. `feat: manage reminders` — Added full reminder CRUD (`ReminderFormSheet`, `ReminderDetailScreen`) with validation and persistence.
11. `feat: integrate Google Maps` — Integrated `google_maps_flutter` and Android Maps SDK without hardcoded secrets.
12. `feat: add live location` — Added live device GPS positioning, permission handling, and refresh controls.
13. `feat: add place search` — Integrated Google Places API (New) autocomplete, place details, and attribution.
14. `feat: save places` — Added draggable map pin reverse geocoding, adjustable radius, and `SavedPlacesScreen`.
15. `feat: configure location reminders` — Linked saved places, arrival/departure triggers, and geofence radius to reminders.
16. `feat: implement geofencing` — Implemented native Android `GeofencingClient` + `GeofenceBroadcastReceiver` with background permission & battery prompts.
17. `feat: add notifications` — Added `flutter_local_notifications` with channels, deduplication, and tap-to-open routing.
18. `feat: add recurring reminders` — Added one-time, daily, weekly, monthly, and custom repeats with pause/resume/cancel.
19. `feat: organize reminders` — Added `Shopping`, `College`, `Work`, `Personal`, custom categories, search, sorting, and multi-filters.
20. `feat: add shared reminders` — Added collaborator invites, ownership enforcement, and `firestore.rules`.
21. `feat: add calendar` — Added monthly `CalendarScreen` with date markers and day-specific reminder creation.
22. `feat: add profile settings` — Added `ProfileScreen` with safe profile editing and persisted theme/notification/location settings.
23. `feat: add analytics and accessibility` — Added `AnalyticsHelpers`, `ReminderAnalyticsCard`, `Semantics` labels, and scalable text.
24. `test: verify app features` & `build: prepare release APK` — Ran full analysis, 41 automated tests, and built `app-release.apk`.

## TECHNICAL ASPECTS
- **Framework & Language**: Flutter `3.50.4`, Dart `3.14.4`, Material 3 (`material_ui`).
- **State & Local Persistence**: `ChangeNotifier` (`AppState`) backed by JSON in `SharedPreferences` (`LocalStorage`) and encrypted session tokens in `flutter_secure_storage`.
- **Maps, Location & Geofencing**: `google_maps_flutter`, `geolocator`, Google Places API (New) + Geocoding API over `http`, and native Android `GeofencingClient` (`com.google.android.gms:play-services-location:21.3.0`) via `MethodChannel` / `EventChannel` and `GeofenceBroadcastReceiver`.
- **Notifications & Scheduling**: `flutter_local_notifications` and `timezone` with exact/inexact Android scheduling fallback and 2-minute alert deduplication.
- **Security**: No hardcoded API keys (`MAPS_API_KEY` via `android/local.properties` or `--dart-define`), `firestore.rules` for owner/collaborator access control, and input sanitization via `ValidationHelpers`.

## OUTCOMES
- Complete offline-first and cloud-ready reminder application with 41/41 passing unit and widget tests and `flutter analyze` reporting zero issues.
- Verified Android release APK built at `build/app/outputs/flutter-apk/app-release.apk`.

## HOW IT REACHES THE END USER
- Distributed as a signed Android APK (`app-release.apk`) or via Google Play Store / internal app sharing.
- End users install the APK, grant location and notification permissions when prompted, and immediately use reminders, maps, calendar, and analytics on their device.

## WORKFLOW
1. **Cold Start**: Branded `SplashScreen` initializes `AppState`, `AuthService`, and `NotificationService`.
2. **Authentication**: Signed-out users sign in, register, or reset their password; signed-in users land on `MainShellScreen`.
3. **Create & Organize**: Users create time-based, recurring, or location-triggered reminders from the Dashboard, Reminders tab, or Calendar.
4. **Geofence & Notify**: Native Android geofencing and scheduled notifications alert users on arrival, departure, or due time; tapping opens `ReminderDetailScreen`.
5. **Collaborate & Customize**: Owners share reminders with registered users and customize theme, notification, and location settings in `ProfileScreen`.

## FEATURE ENHANCEMENT
- Cloud Firestore real-time two-way sync for reminders and saved places across multiple devices.
- iOS `CLLocationManager` geofencing and APNs push notifications for cross-device parity.
- Smart snooze options and home-screen widgets for upcoming reminders.

---

## Google Maps Configuration (Android)

The Android Maps SDK reads the API key from the `MAPS_API_KEY` manifest placeholder configured in `android/app/build.gradle.kts` and `android/app/src/main/AndroidManifest.xml`. **Never commit API keys to source control.**

1. In Google Cloud Console, enable **Maps SDK for Android** and **Places API (New)**, then create an API key.
2. Restrict the key to **Android apps** using package name `com.example.awareva_app` and your signing certificate's SHA-1 fingerprint, and restrict its API scope to **Maps SDK for Android**.
3. Add the key locally in the gitignored `android/local.properties` file (or pass it via the `MAPS_API_KEY` environment variable):
   ```properties
   MAPS_API_KEY=your_restricted_android_maps_api_key
   ```
4. Pass `--dart-define=MAPS_API_KEY=your_restricted_android_maps_api_key` when running/building if you also want the Dart UI to detect the key at compile time.
