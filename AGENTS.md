# AGENTS.md

Notes for coding agents working on **Takto**: a Flutter app (Android, iOS, web, Linux, Windows, Mac) that shows
departures for Swiss public transport. Live data comes from OJP 2.0 (opentransportdata.swiss).
Without a connection, the app uses an offline timetable pack built from the national GTFS feed.
Start with `README.md` for the architecture.

## Layout

| Path | What |
|---|---|
| `app/lib/main.dart`, `app.dart` | Start-up (pack auto-update, glass init), theme, tab shell |
| `app/lib/data/ojp_client.dart` | OJP 2.0 requests and XML parsing (StopEvent, TripInfo, LocationInformation) |
| `app/lib/data/repository.dart` | Live-first data access, offline fallback, caching, merging duplicate trips |
| `app/lib/data/timetable_db.dart`, `store/` | Offline SQLite pack (io / web variants) |
| `app/lib/data/pack_manager.dart` | Pack download, update check, auto-install on Wi-Fi |
| `app/lib/data/settings_store.dart` | Preferences (favourites, recents, minutes/clock, glass look) |
| `app/lib/ui/` | Screens; `adaptive.dart` (Material vs. Cupertino), `glass.dart` (iOS Liquid Glass) |
| `app/lib/l10n/` | `app_{en,de,fr,it}.arb` plus generated `app_localizations*.dart` |
| `app/lib/ui/split_view.dart` | Two columns on iPads and in wide windows (desktop, web); tabs open screens with `SplitView.open` |
| `app/lib/ui/desktop.dart` | Linux, Windows, Mac: width limit, mouse; `isDesktop` |
| `app/linux/runner/system_theme.cc` | Light or dark on Linux (portal, then the GTK theme's colours), handed to `app/lib/ui/system_theme.dart` |
| `app/linux/packaging/` | tar.gz and AppImage; AppImages find updates through the `.zsync` file in the GitHub release `appimage` (don't delete it) |
| `app/test/` | Unit tests, OJP fixtures, golden screenshots (`screenshots_test.dart`) |
| `pipeline/` | Python, stdlib only: GTFS → `switzerland.sqlite.gz` + `manifest.json` |
| `proxy/` | Cloudflare Worker between app and OJP: holds the key, caches answers for all users (`npm test`) |
| `server/` | Submodule from the private repo `pick2510/takto-server` (`git submodule update --init`): own live server (GTFS + GTFS-RT + GTFS-SA → OJP answers), behind the worker (`python3 -m unittest server/test_server.py`). Commit there first, then the new pointer here. |
| `.github/workflows/` | `timetable.yml` (pack), `testflight.yml`, `ios.yml`, `web.yml` (GitHub Pages), `android.yml` and `desktop.yml` (both into the GitHub release `v<version>` through `.github/release.sh`) |

## Commands

Run from `app/` unless noted:

```sh
flutter pub get                       # also regenerates l10n from the ARB files
dart format -l 120 lib test           # line length 120, always
flutter analyze                       # must report "No issues found!"
flutter test                          # all tests, including golden screenshots
flutter test test/screenshots_test.dart --update-goldens   # after intended UI changes
flutter run --dart-define-from-file=secrets.json           # with live data
python3 -m unittest pipeline/test_build_packs.py           # from repo root
```

Before you finish a change, all of these must hold:
- `flutter analyze` is clean.
- `flutter test` passes.
- The updated goldens have been looked at: open the PNGs in `app/test/screenshots/`, and
  don't just regenerate them.

## Secrets: never commit or print them

- The OJP API key lives only in `app/secrets.json`. That file is git-ignored; pass it with
  `--dart-define-from-file=secrets.json`. Never paste the key into code, tests, logs or commit
  messages.
- Before every commit, check that no key is tracked:
  `git grep -l "eyJvcmciOi" -- ':!AGENTS.md' || echo "key not tracked"`. The pattern is the
  generic start of such a key (`{"org":` in base64), which is why this file is excluded.
- Apple and App Store secrets are GitHub repository secrets. The maintainer sets them with
  `gh secret set`. Never ask for them in chat and never write them to files.

## Conventions

- **Four languages for every user-visible string:** add the key to all four `app_*.arb` files
  (English is the template; add `@key` placeholders there), then run `flutter pub get`.
  - Use the global `t` from `lib/l10n/l10n.dart` (e.g. `t.fromNow`).
  - Use Swiss usage: German has no ß, and French and Italian follow SBB wording.
  - iOS permission texts are in `ios/Runner/*.lproj/InfoPlist.strings`.
- **Platform look:**
  - Android is Material.
  - iOS uses Cupertino icons and the glass bars from `liquid_glass_widgets`. That package is
    pinned at an exact version, so bump it deliberately.
  - Branch with `isApple(context)`, `pickIcon`, `BarButton` and `settingsIcon` instead of
    checking the platform ad hoc.
- **Tests run without a network.** `FakeRepository` in `screenshots_test.dart` supplies the
  sample data with a fixed clock (2026-12-14 08:00); screens take `now:` for that. OJP parsing
  is tested against real responses in `test/fixtures/`.
- **Comments** say why, not what.
- **Commits:** write commit messages as one descriptive sentence; add no attribution lines.
  Every push to `main` that touches `app/**` triggers the TestFlight, iOS and Web workflows, so
  don't push half-finished UI.

## Domain knowledge that is easy to get wrong

- **One trip can appear several times in OJP StopEvent responses:** as a timetable copy
  (`:plan:`), an operator copy, and a PostAuto dispatch copy (`itcs-dispo`).
  - The dispatch copy has no train number, and TripInfo returns no stops for it.
  - `dropDuplicateTrips` in `repository.dart` merges the copies:
    - first by line, route and **planned start time** at the first stop;
    - otherwise by line and train number;
    - only then by a 2-minute fallback.
  - Never match on estimated times: a late bus must still merge, however late it is.
- **Journey stops** (`Repository.trip`) are tried in this order:
  1. TripInfo for the trip itself;
  2. a StopEvent request with previous and onward calls (this keeps live times);
  3. TripInfo for the other copies;
  4. the offline pack.
- **Stop ids are SLOIDs** (`ch:1:sloid:3000`), the same online and offline.
- **The free API plan allows 50 requests a minute and 20 000 a day.** Keep the caching in
  `repository.dart` intact: 30 s for departures, shared in-flight requests, 60 s for journeys.
  Don't add calls in loops.
- **Times:** on a board that starts at a picked time or an arrival time, show clock times,
  because "3′" would read as three minutes from now.
- **The timetable workflow** only builds when the feed file name (from the permalink redirect)
  or the hash of `pipeline/` changed. That identity is recorded in the release notes.

## Don'ts

- Don't use SBB, ZVV or other operator logos in icons or assets. Line colours come from the
  CC0 data in `app/assets/line_colors.json`.
- Don't commit `*.apk`, `dist/`, `gtfs.zip` or `secrets.json`.
- Don't commit without the maintainer asking, and don't force-push `main`.
