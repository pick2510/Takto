# Takto

Departures for Swiss public transport on Android, iOS, the web, Linux, Windows and the Mac. Takto started as a
successor to the abandoned Wemlin departures app (2.9.15, Netcetera); it is an independent project.
It shows departures for any stop in Switzerland:

* **Live** whenever there is a connection: delays, platform changes, cancellations and
  service alerts from the [OJP 2.0 API](https://opentransportdata.swiss/en/cookbook/open-journey-planner-ojp-landing-page/)
  of opentransportdata.swiss.
* **Offline** otherwise: the complete Swiss timetable (about 30 MB download, 94 MB on the
  device) is downloaded once; new versions are installed automatically on Wi-Fi (on mobile
  data, Settings offers them). A new pack is only published when opentransportdata.swiss
  publishes new data.
* **In four languages:** German, French, Italian and English, following the phone's language.
  Texts live in `app/lib/l10n/app_*.arb`; service alerts come from the API in the same language.

![Departures](docs/screenshots/01_departures.png)

What the original app could do and how it maps to this one: [docs/FEATURES.md](docs/FEATURES.md).

## Layout

| Path | What |
|---|---|
| `app/` | Flutter app (Android, iOS, web, Linux, Windows, Mac) |
| `pipeline/` | Python (stdlib only): national GTFS → compact SQLite pack + `manifest.json` |
| `.github/workflows/timetable.yml` | Checks daily for a new GTFS feed; only then builds and publishes the pack as a GitHub release |
| `.github/workflows/desktop.yml` | Builds the Linux (tar.gz, AppImage), Windows (installer) and Mac (dmg) apps into the GitHub release `v<version>`, next to the APK |
| `docs/` | Feature inventory of the original app, screenshots |

## How it works

```
GTFS (opentransportdata.swiss, ~130 MB zip, 2 GB unzipped)
  └─ pipeline/build_packs.py ──► switzerland.sqlite.gz + manifest.json  (GitHub release)
                                         │ download once, update when newer
App ── online ──► OJP 2.0 (StopEvent, TripInfo, LocationInformation)  ── live data
    └─ offline ─► switzerland.sqlite (departures, journeys, search, nearby)
```

The pack stores each distinct trip shape ("pattern": stops + relative times) once, plus a
start time and a calendar bitset per trip. 1.5 M trips compress into 62 k patterns, and a
departure query takes 1–2 ms. Stop ids are SLOIDs (`ch:1:sloid:3000`), the same ids OJP uses,
so a stop found offline can be queried live and vice versa.

### Keeping API usage low

The free plan allows 50 requests a minute and 20 000 a day per key (`lib/data/repository.dart`):

* Live departures of a stop are reused for 30 s, and simultaneous requests share one call.
  So the favorites preview and opening the board cost one request.
* "Show the next 10 / 24 hours" makes no extra request: the live answer covers the next
  ~40 departures, and later ones come from the offline timetable.
* Journeys are cached for 60 s; online search and nearby (only used without the offline pack) for 10 min.
* Search and nearby use the offline pack, which costs nothing.
* The board refreshes every 30 s only while it is on screen and the app is in the foreground.

For a published app with many users, a shared caching proxy (e.g. a Cloudflare Worker keyed
by stop, 30 s TTL) would let everyone looking at the same stop share one request.

## Getting started

**API key (for live data):** create a free key for "OJP 2.0" (not OJP 1.0) at
<https://api-manager.opentransportdata.swiss/> (50 requests/min, 20 000/day). Paste it in the
app under Settings, or build it in from a git-ignored file:

```sh
echo '{"OJP_TOKEN": "<your key>"}' > app/secrets.json
cd app && flutter run --dart-define-from-file=secrets.json
```

An APK built this way contains the key: don't share it.

**Offline timetable:** push this repo to GitHub, run the *Timetable pack* workflow once
(Actions tab), and set the manifest URL when building the app:

```sh
cd app
flutter run --dart-define-from-file=secrets.json \
            --dart-define=PACK_MANIFEST_URL=https://github.com/<you>/<repo>/releases/latest/download/manifest.json
```

Or build the pack locally:

```sh
curl -L -o gtfs.zip https://data.opentransportdata.swiss/dataset/timetable-2027-gtfs2020/permalink
python3 pipeline/build_packs.py gtfs.zip --out dist      # ~1 min, ~1.2 GB RAM
```

## Tests

```sh
python3 -m unittest pipeline/test_build_packs.py   # pipeline
cd app && flutter test                              # offline queries, OJP parser, screenshots
flutter test --update-goldens --tags screenshots    # re-render docs screenshots (then copy to docs/)
python3 pipeline/make_test_fixture.py               # rebuild the mini pack the Dart tests use
```

### On a device

```sh
cd app
flutter drive --driver=test_driver/integration_test.dart \
              --target=integration_test/app_test.dart -d <device>
```

This walks through the real app, downloading the timetable if needed, and saves screenshots to
`app/build/device_screenshots/`. On Linux, Windows and the Mac, run
`flutter test integration_test/app_test.dart -d <linux|windows|macos>` instead.

## Line colours

Line badges use the operators' official colours from
[Traewelling/line-colors](https://github.com/Traewelling/line-colors) (`line-colors-CH.csv`, CC0),
collected from the network maps (e.g. ZVV Netzplan Stadt Zürich 2026). `pipeline/make_line_colors.py`
turns it into `app/assets/line_colors.json`, keyed by operator id (the GTFS agency id, which OJP also
uses: `ojp:849` is VBZ) and line. Lines without published colours get a neutral badge. Every
PostAuto / CarPostal / AutoPostale line is yellow with black text, whatever the line lists say.

The Zürich S-Bahn and Stadtbus Winterthur colours come from the ZVV network maps
(`zvv-verbund.pdf`, `stadt-winterthur.pdf`), read out of the PDFs into `pipeline/line_colors_zvv.csv`.
S-Bahn colours are regional, since SBB runs an S3 in Zürich, Basel and Bern: the app picks the
network whose area contains the stop.

## Without the download

The apps work before the timetable is downloaded: they read the same server copy as the web
version, block by block (16 KB) with HTTP range requests, and keep what they fetched in the cache
directory (`lib/data/store/remote_timetable_io.dart`). Boards opened once then also work offline.
Downloading the timetable in Settings (about 30 MB) makes everything work offline.

## Web version

<https://pick2510.github.io/Takto/> shows the timetable in the browser, without real-time
data and without downloading it first. SQLite runs in the browser
([sql.js-httpvfs](https://github.com/phiresky/sql.js-httpvfs)) and reads only the pages a query
needs from a copy on GitHub Pages, with HTTP range requests. `pipeline/make_web_db.py` builds that
copy with everything one screen needs in one place: a departure board is one compressed block per
stop (Zürich HB: about 30 KB), a journey one block per trip pattern. Opening Zürich HB the first
time costs about 20 requests and 260 KB, most of it the service calendars, which load once.

The "Web" workflow publishes it after every app change and every new timetable.

## iPhone

The "iOS" workflow builds on a GitHub macOS runner. It produces an unsigned `.ipa` and screenshots
from the iPhone simulator, both attached to the run as artifacts.

## Roadmap

Open work, the plan for a shared real-time server, and API costs: [ROADMAP.md](ROADMAP.md).
