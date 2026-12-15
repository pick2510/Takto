# Takto OJP proxy

A Cloudflare Worker between the app and OJP 2.0 (opentransportdata.swiss). It exists for two reasons:

- **The key stays off the phones.** The worker holds it as a secret and adds it to each request. A key built
  into the app can be extracted by anyone, and every install would share its quota.
- **Users share answers.** Each answer is kept for 30 s (departures), 60 s (journeys) or an hour (stop search).
  Everyone looking at the same stop in that time gets the same answer, so the free plan's limit
  (50 requests a minute, 20 000 a day per key) depends on how many stops are looked at, not on how many people
  use the app. When OJP refuses (too many requests, outage), an answer up to 10 minutes old stands in.

The app sends its usual OJP requests, only to the worker and without a key. The worker passes on only the three
request types the app makes (StopEvent, TripInfo, LocationInformation), with at most 200 results, so it is no
open gateway to the API.

## Deploy

Needs a free Cloudflare account and Node.

```sh
cd proxy
npm install
npx wrangler login                 # opens the browser
npx wrangler secret put OJP_TOKEN  # paste the key at the prompt; it is stored encrypted, never in a file
npx wrangler deploy                # prints the address, https://takto-ojp.<account>.workers.dev
```

Check it with a request from the app's tests, e.g. by running the app against it:

```sh
cd ../app
flutter run --dart-define=OJP_PROXY=https://takto-ojp.<account>.workers.dev
```

Responses carry `X-Takto-Cache: HIT`, `MISS` or `STALE`.

## Builds

The TestFlight workflow builds the address in from the repository *variable* (not secret) `OJP_PROXY`:

```sh
gh variable set OJP_PROXY --body https://takto-ojp.<account>.workers.dev
```

With it set, the app no longer uses a built-in key, and the `OJP_TOKEN` repository secret can be deleted.
A key a user enters in the settings still goes straight to OJP.

## Caching

The worker first looks in its own memory (per instance), then in the Cloudflare cache of the data centre
(the Cache API, which Cloudflare documents for Workers on a custom domain; on `workers.dev` the memory cache
alone still does most of the work). Equal requests arriving at the same time share one call to OJP.
Requests count as equal regardless of their timestamps, message ids and the seconds of the departure time.

## Limit per address

Each IP address may make 120 requests a minute that the cache cannot answer (the `PER_IP`
rate-limiting binding in `wrangler.toml`); cache hits are not counted. Above that, the worker answers
with a recent expired answer if it has one, else 429, and the app shows the offline timetable. This
keeps a script from using up the OJP key's quota or loading the own server. Cloudflare counts per
data centre and approximately; if the limiter fails, requests go through.

## Own server (optional)

With `ORIGIN_URL` set, every request (boards, journeys, stop search) goes first to Takto's own server
(`server/`, GTFS-RT behind a Cloudflare Tunnel), with the secret `ORIGIN_SECRET` in the `X-Takto-Secret`
header. OJP only stands in when the server refuses, fails or takes longer than 2.5 s. The header
`X-Takto-Source` says which one answered.

`GET /formation?journey=…&day=…` (train formations) goes only to the own server, since OJP has none;
answers are kept for 2 minutes.

## Tests

```sh
npm test   # node --test, no network and no Cloudflare account needed
```

The free Workers plan allows 100 000 requests a day.
