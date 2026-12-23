# Budget Tracker

A simple budget app. Write what you spend, such as `Lunch 18`, and your budgets answer.

- Android: install the `.apk` by hand.
- iPhone: open the web version in Safari, then Share, Add to Home Screen.

Records stay on the device. Settings has a backup file to save and restore.

## Working on it

Flutter 3.38.5.

```sh
flutter pub get
flutter analyze
flutter test
```

`SHOTS=/some/folder flutter test test/app_test.dart` also saves a picture of each screen
(set `FLUTTER_ROOT` to see the icons).

- `lib/data/`: money rules, storage and backup. Amounts are whole sen, and every balance is
  worked out from the list of entries, never stored.
- `lib/ui/`: the screens. `palette.dart` holds the seven colour looks.
- `web/sqlite3.wasm` belongs to the `sqlite3` package version in `pubspec.lock`. Update both together.
- `tool/icons.py` draws the app icons.

## Releasing

Raise `version` in `pubspec.yaml` first. The number after `+` must go up each time.

**Android.** The signing key is not in this repository. Copy `key.properties` into `android/`, with
`storeFile`, `storePassword` and `keyAlias`, then run `flutter build apk --release`. Always use the
same key: Android refuses an update signed with another one, and removing the app removes its records.

**Web.** `.github/workflows/web.yml` tests each push to `main`. While the repository is public, it
also publishes to GitHub Pages (Settings, Pages, Source: GitHub Actions).
