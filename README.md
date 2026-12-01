# NutriMate

## Download APK (Android)

[![Download NutriMate APK](https://img.shields.io/badge/Android-Download%20APK-3DDC84?logo=android&logoColor=white)](https://drive.google.com/uc?export=download&id=1sdhzovNaNAIJJr8nWlPy2mIRgMuFxps1)

[Download NutriMate APK](https://drive.google.com/uc?export=download&id=1sdhzovNaNAIJJr8nWlPy2mIRgMuFxps1)

> The download link is a placeholder. Replace it with the shareable link to the published APK.

To install the APK on Android:

1. Download the APK to your device.
2. If prompted, allow your browser or file manager to install apps from this source.
3. Open the downloaded APK and follow the installation prompts.

Only install APKs from a source you trust.

## Project Overview

NutriMate is a Flutter app for discovering meals and building healthier eating habits. Explore recipes, plan meals, record what you eat, and review nutrition insights in one place.

## Key Features

- **Meal discovery:** Browse and search recipes, with category, cuisine/area, and ingredient-based discovery.
- **Meal details:** View recipe information and cooking instructions, and open available cooking videos.
- **Meal planning:** Plan meals by day or week and meal slot, navigate the calendar, and configure reminder times.
- **Meal logging and history:** Record meals and review past logs.
- **Nutrition insights:** Review calorie and macronutrient summaries across today, week, month, or a custom date range.
- **Meal reminders:** Schedule local notifications for planned meals and open the relevant meal from a reminder.
- **Favorites:** Save meals for quick access.
- **NutriAI:** Analyze meal descriptions and explore healthier alternatives.
- **Guest access:** Explore recipes without signing in. Features that require an account ask guests to sign in or register.
- **Personal settings:** Edit profile details, choose light or dark appearance, and manage notification preferences.

## Tech Stack & Architecture

- **Framework:** Flutter and Dart.
- **State management:** `flutter_bloc` with Cubit for app and feature state.
- **Authentication:** Firebase Authentication, Firebase UI Auth, and Google sign-in.
- **Local persistence:** SQLite through `sqflite` for cached meals, planned meals, favorites, meal logs, and in-app notifications. `shared_preferences` stores lightweight preferences.
- **Notifications:** `flutter_local_notifications` with `timezone` and `flutter_timezone` for scheduled meal reminders.
- **Recipe data:** TheMealDB API, accessed through `dio`.
- **Nutrition and AI services:** Configurable backend endpoints used for nutrition calculations, meal analysis, and healthier alternatives.
- **Other integrations:** `image_picker` for profile photos and `youtube_player_iframe` for cooking videos.

### Project structure

```text
lib/
  core/
    network/       API clients and service configuration
    services/      Shared app services, including meal reminders
    utils/         Shared presentation utilities
  data/
    dataresource/  API and local database data sources
    models/        Data and persistence models
    repositories/  Data access and domain-facing repositories
  presentation/
    cubit/         Cubits and state classes
    models/        Presentation-specific models
    pages/         App screens
    widgets/       Shared and feature-specific UI widgets
  main.dart        App initialization and root navigation
```

There is no top-level `lib/features/` directory in this repository; feature screens and state are organized under `lib/presentation/pages/` and `lib/presentation/cubit/`.

## Getting Started (Local Setup)

### Prerequisites

- Flutter SDK with a Dart SDK compatible with the project constraint (`^3.12.2` in `pubspec.yaml`).
- Android Studio with the Android SDK and an emulator or connected Android device.
- VS Code with the Flutter and Dart extensions, or Android Studio as your IDE.
- A Firebase project if you want to use authentication and Google sign-in.

### Setup

1. Clone the repository and enter the project directory:

   ```bash
   git clone https://github.com/donia-201/NutriMate.git
   cd NutriMate
   ```

2. Install the Dart and Flutter dependencies:

   ```bash
   flutter pub get
   ```

3. Configure Firebase for your own project. The app initializes Firebase using `lib/firebase_options.dart`; that generated file and the platform configuration files (`android/app/google-services.json` and `ios/Runner/GoogleService-Info.plist`) are intentionally excluded from version control. Install and run the FlutterFire CLI to generate the options for your platforms:

   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```

   Follow Firebase's setup instructions for Android and any other target platform. Configure Google sign-in in Firebase and provide the appropriate client ID in `lib/core/app_config.dart`. Do not commit private credentials, signing keys, or service secrets.

4. If you use your own AI or nutrition backend, configure the compile-time endpoint values supported by the app: `AI_API_BASE_URL` and `NUTRITION_API_BASE_URL`. For example:

   ```bash
   flutter run --dart-define=AI_API_BASE_URL=https://your-ai-service.example/ --dart-define=NUTRITION_API_BASE_URL=https://your-nutrition-service.example/api/
   ```

   These settings are optional when using the application's configured defaults. Never place private tokens or secrets in this README or commit them to source control.

### Run the app

Start the app on an available emulator or device:

```bash
flutter run
```

Run the test suite:

```bash
flutter test
```

Build a release APK for Android:

```bash
flutter build apk --release
```

The generated APK is normally written to `build/app/outputs/flutter-apk/app-release.apk`.
