// Takto's OJP proxy: a Cloudflare Worker between the app and OJP 2.0 (opentransportdata.swiss).
//
// The app sends the same OJP requests it would send to the API, without a key. The worker adds
// the key (a Worker secret, so it never ships in the app) and keeps each answer briefly, so
// everyone looking at the same stop shares one API request: the free plan's limit (50 a minute,
// 20 000 a day per key) then depends on how many stops are looked at, not on how many people.
//
// Only the three requests the app makes are passed on, and only small ones: the worker is no
// open gateway to the API on the key's quota.

export const UPSTREAM = 'https://api.opentransportdata.swiss/ojp20';

/** Seconds an answer is served from the cache, per request type (as long as the app's own caches). */
export const TTL = {
  OJPStopEventRequest: 30,
  OJPTripInfoRequest: 60,
  OJPLocationInformationRequest: 3600,
};

/**
 * Requests Takto's own server (GTFS-RT behind a Cloudflare Tunnel) answers when ORIGIN_URL is set:
 * all the app makes. OJP then only stands in when the server refuses, fails or is too slow.
 */
export const ORIGIN_TYPES = new Set(['OJPStopEventRequest', 'OJPTripInfoRequest', 'OJPLocationInformationRequest']);

/** Milliseconds to wait for the own server before asking OJP instead. */
export const ORIGIN_TIMEOUT = 2500;

/** Seconds an expired answer is kept to stand in when OJP refuses (too many requests, outage). */
export const STALE = 600;

/** The app's requests are about 1 KB; anything much larger is not from the app. */
const MAX_BODY = 16 * 1024;

/** Departures per request: the app asks for 40, or 120 for a long window without the timetable. */
const MAX_RESULTS = 200;

/**
 * Only requests the cache cannot answer count against an address's limit per minute (env.PER_IP,
 * a rate-limiting binding: the number is in wrangler.toml). Cache hits are free, so many phones
 * behind one mobile network address are fine; a script asking for ever new stops is not.
 *
 * False when [request]'s address has used up its requests this minute; true without the binding. */
async function allowed(request, env) {
  if (!env.PER_IP) return true;
  const ip = request.headers.get('CF-Connecting-IP') ?? 'unknown';
  try {
    return (await env.PER_IP.limit({ key: ip })).success;
  } catch {
    return true; // a fault in the limiter must not take live data away
  }
}

const tooMany = { 'Retry-After': '60' };

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
  'Access-Control-Max-Age': '86400',
};

/**
 * The request with what differs between otherwise equal requests taken out: timestamps and
 * message ids, and the departure time rounded down to the minute ("now" is a different second
 * on every phone). Rounding down only adds departures, which the app drops itself.
 */
export function normalize(xml) {
  return xml
    .replace(/<siri:RequestTimestamp>[^<]*<\/siri:RequestTimestamp>/g, '<siri:RequestTimestamp/>')
    .replace(/<siri:MessageIdentifier>[^<]*<\/siri:MessageIdentifier>/g, '<siri:MessageIdentifier/>')
    .replace(
      /<DepArrTime>(\d{4}-\d\d-\d\dT\d\d:\d\d)(?::\d\d(?:\.\d+)?)?(Z|[+-]\d\d:\d\d)?<\/DepArrTime>/g,
      (_, minute, zone) => `<DepArrTime>${minute}:00${zone ?? 'Z'}</DepArrTime>`,
    );
}

/** What is sent to OJP: the normalized request with the time it is sent. */
export function forwarded(normalizedXml, now) {
  const stamp = new Date(now).toISOString();
  let n = 0;
  return normalizedXml
    .replace(/<siri:RequestTimestamp\/>/g, `<siri:RequestTimestamp>${stamp}</siri:RequestTimestamp>`)
    .replace(/<siri:MessageIdentifier\/>/g, () => `<siri:MessageIdentifier>takto-${++n}</siri:MessageIdentifier>`);
}

/** The request type, if it is one the app makes; null otherwise. */
export function requestType(xml) {
  const m = xml.match(/<(OJP(?:StopEvent|TripInfo|LocationInformation)Request)>/);
  const others = xml.match(/<OJP\w+Request>/g) ?? [];
  return m && others.length === 1 ? m[1] : null;
}

async function sha256(text) {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

function reply(body, status, extra = {}) {
  return new Response(body, {
    status,
    headers: { 'Content-Type': 'application/xml; charset=utf-8', ...CORS, ...extra },
  });
}

/** Answers kept in this Worker instance: always works, also where the Cache API stores nothing. */
const memory = new Map();
/** Requests to OJP under way, so simultaneous equal requests share one. */
const inFlight = new Map();
const MEMORY_ENTRIES = 500;

function remember(key, entry) {
  memory.delete(key);
  memory.set(key, entry);
  if (memory.size > MEMORY_ENTRIES) memory.delete(memory.keys().next().value);
}

/** For tests: starts with empty caches. */
export function resetForTests() {
  memory.clear();
  inFlight.clear();
}

/**
 * Handles one request. [deps] replaces the platform in tests: fetch, the Cache API's cache
 * (null where there is none), the clock and ctx.waitUntil.
 */
export async function handle(request, env, deps) {
  const { fetch: fetchUpstream, cache, now, waitUntil } = deps;
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  if (request.method === 'GET' && new URL(request.url).pathname === '/formation') {
    return formation(request, env, deps);
  }
  if (request.method !== 'POST') return reply('POST an OJP 2.0 request', 405, { Allow: 'POST, OPTIONS' });
  if (!env.OJP_TOKEN) return reply('OJP_TOKEN is not set on the worker', 500);

  const length = Number(request.headers.get('Content-Length') ?? 0);
  if (length > MAX_BODY) return reply('request too large', 413);
  const xml = await request.text();
  if (xml.length > MAX_BODY) return reply('request too large', 413);
  const type = requestType(xml);
  if (!type) return reply('only StopEvent, TripInfo and LocationInformation requests', 400);
  const results = Number(xml.match(/<NumberOfResults>(\d+)<\/NumberOfResults>/)?.[1] ?? 0);
  if (results > MAX_RESULTS) return reply(`at most ${MAX_RESULTS} results`, 400);

  const ttl = TTL[type];
  const normal = normalize(xml);
  const key = await sha256(normal);
  const cacheUrl = `https://ojp-cache.takto.invalid/${key}`;
  const t = now();

  // 1. This instance's memory, 2. the data centre's cache.
  let kept = memory.get(key);
  if (!kept && cache) {
    const hit = await cache.match(cacheUrl);
    if (hit) {
      kept = { body: await hit.text(), storedAt: Number(hit.headers.get('X-Stored-At')) };
      remember(key, kept);
    }
  }
  const age = kept ? (t - kept.storedAt) / 1000 : Infinity;
  if (kept && age < ttl) return reply(kept.body, 200, { 'X-Takto-Cache': 'HIT', Age: String(Math.floor(age)) });

  if (!(await allowed(request, env))) {
    if (kept && age < ttl + STALE) return reply(kept.body, 200, { 'X-Takto-Cache': 'STALE', Age: String(Math.floor(age)) });
    return reply('too many requests', 429, tooMany);
  }

  // 3. The own server if there is one, else (or when it fails) OJP; once for all equal requests arriving meanwhile.
  let pending = inFlight.get(key);
  if (!pending) {
    pending = (async () => {
      const body0 = forwarded(normal, t);
      let res = null;
      let source = 'ojp';
      if (env.ORIGIN_URL && ORIGIN_TYPES.has(type)) {
        res = await askOrigin(fetchUpstream, env, body0);
        if (res) source = 'origin';
      }
      res ??= await fetchUpstream(UPSTREAM, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${env.OJP_TOKEN}`,
          'Content-Type': 'application/xml; charset=utf-8',
          'User-Agent': 'Takto-proxy/1.0',
        },
        body: body0,
      });
      const body = await res.text();
      if (res.ok) {
        const entry = { body, storedAt: t };
        remember(key, entry);
        if (cache) {
          const stored = new Response(body, {
            headers: {
              'Content-Type': 'application/xml; charset=utf-8',
              'Cache-Control': `public, max-age=${ttl + STALE}`,
              'X-Stored-At': String(t),
            },
          });
          waitUntil(cache.put(cacheUrl, stored));
        }
      }
      return { status: res.status, body, retryAfter: res.headers.get('Retry-After'), source };
    })().finally(() => inFlight.delete(key));
    inFlight.set(key, pending);
  }

  let res;
  try {
    res = await pending;
  } catch (e) {
    res = { status: 502, body: `OJP unreachable: ${e}` };
  }
  if (res.status === 200) return reply(res.body, 200, { 'X-Takto-Cache': 'MISS', 'X-Takto-Source': res.source });
  // Refused or failed: an answer up to STALE seconds old beats an error.
  if (kept && age < ttl + STALE) {
    return reply(kept.body, 200, { 'X-Takto-Cache': 'STALE', Age: String(Math.floor(age)) });
  }
  return reply(res.body, res.status, res.retryAfter ? { 'Retry-After': res.retryAfter } : {});
}

/**
 * The own server's answer, or null when it has none in time: any error status (it refuses what it
 * cannot answer, e.g. a stop it does not know, or when its live data is stale), a timeout or no
 * connection. The secret header keeps everyone but this worker out.
 */
async function askOrigin(fetchUpstream, env, body) {
  const timeout = Number(env.ORIGIN_TIMEOUT_MS ?? ORIGIN_TIMEOUT);
  const abort = new AbortController();
  let timer;
  try {
    const res = await Promise.race([
      fetchUpstream(env.ORIGIN_URL, {
        method: 'POST',
        headers: {
          'X-Takto-Secret': env.ORIGIN_SECRET ?? '',
          'Content-Type': 'application/xml; charset=utf-8',
          'User-Agent': 'Takto-proxy/1.0',
        },
        body,
        signal: abort.signal,
      }),
      new Promise((_, reject) => {
        timer = setTimeout(() => {
          abort.abort();
          reject(new Error('timeout'));
        }, timeout);
      }),
    ]);
    return res.ok ? res : null;
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

/** Seconds a train's formation is kept here; the server keeps its own answers longer. */
export const FORMATION_TTL = 120;

/**
 * GET /formation?journey=…&day=YYYY-MM-DD: a train's coaches, from the own server only (OJP has
 * none). Kept briefly, so that a train many look at is asked for once.
 */
async function formation(request, env, deps) {
  const json = (body, status, extra = {}) =>
    new Response(body, { status, headers: { 'Content-Type': 'application/json; charset=utf-8', ...CORS, ...extra } });
  if (!env.ORIGIN_URL) return json('{"error":"no formations"}', 404);
  const q = new URL(request.url).searchParams;
  const journey = q.get('journey') ?? '';
  const day = q.get('day') ?? '';
  if (!journey || journey.length > 200 || !/^\d{4}-\d\d-\d\d$/.test(day)) {
    return json('{"error":"journey and day (YYYY-MM-DD) are needed"}', 400);
  }
  const key = `formation|${journey}|${day}`;
  const t = deps.now();
  const kept = memory.get(key);
  if (kept && (t - kept.storedAt) / 1000 < FORMATION_TTL) return json(kept.body, 200, { 'X-Takto-Cache': 'HIT' });
  if (!(await allowed(request, env))) return json('{"error":"too many requests"}', 429, tooMany);
  const url = new URL('formation', env.ORIGIN_URL);
  url.search = new URLSearchParams({ journey, day }).toString();
  try {
    const res = await deps.fetch(url.toString(), {
      headers: { 'X-Takto-Secret': env.ORIGIN_SECRET ?? '', 'User-Agent': 'Takto-proxy/1.0' },
    });
    const body = await res.text();
    if (!res.ok) return json('{"error":"no formation"}', 502);
    remember(key, { body, storedAt: t });
    return json(body, 200, { 'X-Takto-Cache': 'MISS' });
  } catch {
    return json('{"error":"no formation"}', 502);
  }
}

export default {
  async fetch(request, env, ctx) {
    return handle(request, env, {
      fetch: (url, init) => fetch(url, init),
      cache: typeof caches === 'undefined' ? null : caches.default,
      now: () => Date.now(),
      waitUntil: (p) => ctx.waitUntil(p),
    });
  },
};
