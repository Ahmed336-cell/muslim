# Sabeelak (سبيلك)

Prayer times, Quran, adhkar and more — a Flutter app for Android and iOS
(`com.elmoahm.sabeelk`).

## Run it

```sh
flutter pub get          # also generates lib/l10n/app_localizations*.dart
flutter run
```

### Secrets

Keys are read from `--dart-define` first, then from `assets/env/env.json`
(gitignored):

```json
{
  "ISLAMIC_API_KEY": "…",
  "SENTRY_DSN": "",
  "MIXPANEL_TOKEN": ""
}
```

Sentry and Mixpanel are skipped when their value is empty. Without
`ISLAMIC_API_KEY`, calls to islamicapi.com fail with `missing_key`
(prayer times still work offline through `PrayerCalculator`). The file is
bundled into the app, so use a key restricted to this app.

### Local packages

`packages/whisper_ggml` is a path dependency (on-device speech for the
recitation check). Its native build output (`android/.cxx`) is gitignored.

## Project layout

| Folder | What's there |
| --- | --- |
| `lib/main.dart` | Startup, repositories, `MaterialApp` and the tab shell |
| `lib/app_blocs.dart` | Every app-wide bloc/cubit and the listeners that sync them with settings |
| `lib/bloc/` | State (most cubits are `HydratedCubit`s, saved on device) |
| `lib/services/` | APIs, prayer calculation, notifications, audio, backup |
| `lib/screens/`, `lib/widgets/` | UI |
| `lib/l10n/` | `app_en.arb` / `app_ar.arb`; add strings with `tool/l10n_add.py` |
| `android/…/PrayerSilence.kt` | Do Not Disturb during prayer (Android) |
| `lib/services/printed_mushaf.dart`, `mushaf_fonts.dart`, `lib/widgets/printed_page.dart` | Printed mushaf pages (Madinah 1405/1421, tajweed); data and fonts in `tool/mushaf/README.md` |
| `store/` | Play / App Store listing, privacy policy, publish checklist |

## Notes

- **Theme.** Colours come from the static `Palette`; switching light/dark
  restyles the tree in place (see `_AppState` in `main.dart`), so an open
  page stays open. A `CustomPainter` that reads `Palette` directly must
  compare `Palette.dark` in `shouldRepaint`.
- **Backup.** `lib/services/backup.dart` lists the hydrated cubits that go
  into a backup file. A test fails if a new `HydratedCubit` is neither in
  `backupTypes` nor in `notBackedUp`.
- **Adhan timing.** Prayer notifications use exact alarms when Android
  allows them (`SCHEDULE_EXACT_ALARM`); otherwise Reminders shows a prompt
  to allow them.

## Tests

```sh
flutter test                         # unit and widget tests
flutter test integration_test        # on a device or emulator
```
