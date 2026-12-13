# Roadmap

Status as of 13 December 2026. The feature inventory of the original app is in
[docs/FEATURES.md](docs/FEATURES.md).

## Done

- Offline timetable for all of Switzerland: `pipeline/build_packs.py` turns the national GTFS
  into one SQLite pack (30.5 MB download, 94 MB on the device, about 1 min to build).
- GitHub Actions workflow that rebuilds the pack twice a week and publishes it as a release.
- Flutter app (Android and iOS):
  - departure board with relative/clock time and a line filter
  - journey view ("pearl chain")
  - nearby stops with a map
  - stop search
  - favorites, which can be reordered
  - recently viewed stops
  - service alerts
  - settings, including management of the offline timetable
- Live data from OJP 2.0, with the offline timetable as fallback.
- On-device caching to keep API use low (see the README, "Keeping API usage low").
- Tests: 9 for the pipeline, 34 for the app (offline queries, OJP parser including real recorded
  answers, caching and API-call counting, screenshots).

## Next: run it on real devices

- [x] Android toolchain installed; debug APK builds.
- [x] Runs on the Android emulator (API 37) with the national offline timetable. Verified on
      the device: search, offline departures, journey view, favorites, GPS and nearby stops,
      OpenStreetMap map, settings. Screenshots: `docs/screenshots/device/`.
- [x] Live data tested with a real OJP 2.0 key: departures, platforms, delays, alerts, journeys
      and search. Real answers are recorded as test fixtures (`app/test/fixtures/ojp_*.xml`).
      This turned up two bugs that the documentation-based tests had missed: umlauts were
      decoded as Latin-1, and stop-wide alerts were repeated on every row. Both are fixed.
- [x] Repo published at https://github.com/pick2510/WemlinReloaded; the "Timetable pack"
      workflow ran (about 2 minutes) and published the first release.
- [x] In-app timetable download tested on the emulator: 30 MB from the GitHub release,
      checksum verified, installed and used.
- [x] Web version (timetable only) on GitHub Pages: https://pick2510.github.io/WemlinReloaded/,
      queried over HTTP range requests, no download. The apps read the same copy until
      the timetable is downloaded.
- [ ] Try it on a real phone.
- [ ] iOS: build on a Mac, or set up a macOS CI runner (GitHub Actions or Codemagic).

## Feature parity with the original Wemlin

- [ ] Home-screen widget with the departures of a stop (native code: an Android App Widget
      and an iOS WidgetKit extension).
- [ ] Departure notifications for chosen stops, times and weekdays. The original sent them to
      Android Wear; today, scheduled notifications reach watches through system mirroring.
- [ ] Timetable by hour for a stop and line.
- [ ] German, French and Italian UI. The app is English only for now.
- [ ] Optional: a button that opens a ticket app (SBB Mobile, FAIRTIQ).
- [ ] App icon, splash screen and store listing.

## Scaling real-time data: a shared server

**Why.** Today every app install queries OJP directly. That is fine for personal use, but the
free plan is limited per API key:

| OJP 2.0 plan | Requests / min | Requests / day | Cost |
|---|---|---|---|
| Free | 50 | 20 000 | CHF 0 |
| Paid | 2 500 | 1 000 000 | CHF 500 / month |
| Paid | 5 000 | 2 000 000 | CHF 1 000 / month |

Paid plans are arranged through the contact form, and SBB marks prices as subject to change. With
one key built into a published app, the free plan serves roughly a few hundred daily users (my
estimate).

**Idea.** Real-time data for all of Switzerland is available as a single feed: GTFS-RT
(`https://api.opentransportdata.swiss/la/gtfs-rt`, protobuf, Trip Updates for the next 3 hours,
2–5 requests/min per key). A small server fetches it once a minute and answers "departures at
stop X" for every user. Requests to opentransportdata then stay at about 1 per minute, whatever
the number of users.

Fetching this feed on the phone is not an option: it covers the whole country and would cost
several GB of mobile data a day.

**Design**

```
opentransportdata.swiss
  ├─ GTFS static (twice a week) ─┐
  ├─ GTFS-RT (every 60 s) ───────┼─► realtime server ──► GET /departures?stop=ch:1:sloid:3000
  └─ GTFS-SA alerts (every 60 s)─┘      (in-memory)            │
                                                                ▼
                                    app: server → OJP → offline timetable
```

- The server keeps the full static timetable, including GTFS trip_ids. GTFS-RT trip updates
  reference these ids, and `feed_version` in the RT header names the matching static feed.
- It merges delays and cancellations into the scheduled departures, and alerts from the GTFS
  service-alerts feed (`/la/gtfs-sa`, 2 requests/min).
- Responses are cached per stop for 30 s, behind a CDN if needed.
- The app asks the server first, falls back to OJP (with the user's own key or a small built-in
  quota), then to the offline timetable.
- Hosting: a small always-on service, such as a cheap VPS, a free tier or Fly.io. A Cloudflare
  Worker alone is probably not enough, because it has to hold the timetable in memory.

**Limits of GTFS-RT compared with OJP**

| | GTFS-RT server | OJP per stop |
|---|---|---|
| Delays, cancellations | ✅ | ✅ |
| Platform changes | partly (only if a changed stop id is sent) | ✅ |
| Service alerts | separate GTFS-SA feed | ✅ included |
| Look-ahead | 3 hours | any time |
| API requests per user | none | about 1 per stop every 30 s |

OJP stays useful for the journey view (TripInfoRequest) and as a fallback.

**Lighter alternative.** A caching proxy in front of OJP, for example a Cloudflare Worker with
a 30 s TTL per stop. All users looking at the same stop share one request. It is simpler than
the GTFS-RT server, but it still makes one request per stop per 30 s, so usage grows with the
number of distinct stops viewed.

**Open questions**

- [ ] Size of the GTFS-RT protobuf per fetch (the JSON test format is about 11 MB).
- [ ] Rate limit: the GTFS-RT cookbook says 2 requests/min, the limits page says 5.
- [ ] Whether a single API key may serve a published app. The terms allow publishing data "as
      part of an application" and require citing opentransportdata.swiss, but say nothing
      explicit about commercial or app-store use.

## Terms to keep meeting

- Cite opentransportdata.swiss as the source. The About section in Settings does this.
- Update the offline data as often as the source data, which the twice-weekly workflow does.
