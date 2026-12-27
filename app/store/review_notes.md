# App Review notes

Text for the Notes field of "App Review Information" in App Store Connect, written for the reviewer's questions on the
first submission (Guideline 2.1, Information Needed). Keep it in step with the app; the Notes field holds 4000
characters. The screen recording Apple asked for then was attached to the reply in App Store Connect.

---

**1. Purpose and audience**
Takto shows the departures of Swiss public transport (trains, trams, buses, boats, cable cars) for any stop in Switzerland. It is for people who live in or travel through Switzerland and want to know quickly when their next connection leaves, whether it is late or cancelled, from which platform, how full a train is expected to be and what it offers on board. Unlike journey planners it is built around the departure board of a stop, and it keeps working without a connection thanks to an offline copy of the national timetable.

**2. Setup and main features**
No account, login or sample files are needed. After launch:
- Search: type a stop name such as "Zürich HB", "Bern" or "Luzern" and open it to see its departure board with live delays, platforms and alerts.
- Tap a departure to see all stops of the journey; for trains an "On board" section lists expected occupancy and features (restaurant, family coach, bikes).
- Tap the star to add a stop to Favourites, which shows the next departures on the start screen.
- Tap the clock to show the board for another date or time.
- "Nearby" asks for location permission and lists stops around the user. Outside Switzerland it finds none; use search instead.
- Without a network connection, boards come from the offline timetable that the app downloads on first start.
- On an iPad, the tabs (Favourites, Nearby, Search, Settings) are on the left and the opened stop, journey or PDF timetable is on the right. In a narrow window it is one column, as on the iPhone.

**3. External services**
- opentransportdata.swiss (the official open data platform of Swiss public transport): live departures and journeys via its OJP 2.0 API, and the national GTFS timetable.
- Takto's own server, run by the developer behind a Cloudflare Worker: it answers with the open data of opentransportdata.swiss (timetable, real-time data, alerts) or passes the request on to OJP, and caches the answers. It keeps no personal data: its log holds only the time and duration of requests, no IP addresses and no contents.
- GitHub Releases: hosts the offline timetable file built from the GTFS data.
- OpenStreetMap: map tiles in Nearby.
- Apple Core Location: the user's position in Nearby, only while the app is in use. Nearby stops are looked up in the offline timetable on the device; only if it is not available yet is the position sent to OJP to find stops nearby. It is never stored.
There is no analytics, advertising, authentication, payment or AI service.

**4. Regional differences**
The app works the same in all regions. Its content covers Swiss public transport only, so in other countries Nearby finds no stops, while search, boards and journeys for Swiss stops work everywhere.

**5. Third-party material**
All transport data is open data from opentransportdata.swiss, used under its terms of use, which allow use in third-party apps; the app names the source. The app is independent: it contains no logos or trademarks of transport companies, and line colours come from a public-domain (CC0) data set. Public transport information is not a regulated activity that requires a licence.

**6. In-App Purchases**
None. The app is free, without ads, subscriptions or purchases.
