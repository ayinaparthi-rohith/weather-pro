# Weather Pro · 1.0.0

A Flutter weather dashboard for Android, Chrome/Edge and Windows. Dark navy Material 3 interface, responsive panels, local animated weather graphics, current conditions, 24-hour forecast, seven daily forecasts, 15 previous days, favorites, saved preferences, and cached weather. No downloaded background images or API key. Default city: Tadepalligudem (fixed starting city, not GPS).

## Windows quick start

1. Clone this repository. Install a recent stable Flutter SDK and make sure `flutter doctor` can find it. Chrome is sufficient for web; Windows desktop needs Visual Studio C++ desktop development; Android needs Android SDK and a device/emulator.
2. Open PowerShell in the cloned `weather-pro` folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1
cd weather_pro_app
flutter analyze
flutter test
flutter run -d chrome
```

The script generates official platform scaffolding with your installed SDK, copies the source, adds the Android Internet permission, and resolves dependencies. It refuses to overwrite an existing destination. Alternatively, use the existing project method below. Windows desktop: `flutter run -d windows`. Android: `flutter devices`, then `flutter run -d <device-id>`; `flutter build apk --release` for a release APK. Web: `flutter build web`.

## Use in your existing Flutter project

Back up your project. Replace `lib/main.dart` and copy `lib/weather.dart` and `lib/visuals.dart` into `lib/`. Add `http: ^1.2.2` and `shared_preferences: ^2.3.3` to the existing `dependencies` block of pubspec.yaml (do not duplicate keys). Keep `uses-material-design: true` under `flutter`. In `android/app/src/main/AndroidManifest.xml`, add `<uses-permission android:name="android.permission.INTERNET" />` immediately before `<application` if absent. Remove or update the old template widget test; the supplied tests assume the package name `weather_pro`. Run `flutter pub get`, `dart format lib`, `flutter analyze`, then `flutter run -d chrome`. No images folder is required.

## Data & behavior

- Forecast and geocoding: Open-Meteo (https://open-meteo.com/en/docs and https://open-meteo.com/en/docs/geocoding-api). Free endpoint intended for non-commercial use; check provider terms/rate limits before commercial deployment. Forecast data is model-based, not guaranteed live station measurements. Historical tab shows model-derived past weather, not verified observations. No official severe-weather alert feed. No location permission is requested.
- Forecast uses city-local times and km/h wind units. Celsius/Fahrenheit toggle changes temperature only. Daily forecast includes today. The seven-day response always includes enough hours for the next 24 hours.
- Rain, snow, clouds, stars, and a subtle thunderstorm effect use CustomPainter; animation is local to the current weather card and honors the OS reduced-motion setting. No image downloads or animation packages.
- Refresh: manual, pull-to-refresh, and 15-minute intervals while active; refresh on resume if stale. No background service or notification system.
- Favorite cities, selected city, temperature unit, and per-city cached weather are saved locally. A failed refresh displays cached data with a saved-data label and fetch timestamp; a first-time failure displays retry controls. No synthetic weather data is displayed by the app.
- The previous OpenWeather API key is not required or included. Rotate it if it was exposed publicly.

## Files
- `lib/main.dart`: app, layout, search, preferences, update lifecycle and dashboard.
- `lib/weather.dart`: API client, data model, WMO condition mapping and unit formatting.
- `lib/visuals.dart`: procedural weather graphics and temperature chart.
- `test/weather_test.dart`: model and mocked API tests.
- `setup.ps1`: platform scaffold generator.

## Verification status
The code was authored and structurally reviewed in an environment without the Flutter/Dart SDK. Flutter analysis, tests, API requests from the running app, and device builds have not been executed here. Run the commands above before deployment. This is a source release, not a compiled APK or a published app.
