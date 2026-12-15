// Runs the worker's logic in Node (node --test), with OJP and the Cloudflare cache simulated.
import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import { handle, normalize, requestType, resetForTests, STALE, UPSTREAM } from '../src/worker.js';

const env = { OJP_TOKEN: 'secret-key' };

/** An app request as OjpClient sends it, at [when] (the board's "now"), stamped at [sent]. */
function stopEvent(stop, when = '2026-12-14T10:33:17.123Z', sent = '2026-12-14T10:34:17.456Z', id = 'Sto-1') {
  return `<?xml version="1.0" encoding="UTF-8"?>
<OJP xmlns="http://www.vdv.de/ojp" xmlns:siri="http://www.siri.org.uk/siri" version="2.0">
<OJPRequest><siri:ServiceRequest>
<siri:ServiceRequestContext><siri:Language>de</siri:Language></siri:ServiceRequestContext>
<siri:RequestTimestamp>${sent}</siri:RequestTimestamp>
<siri:RequestorRef>Takto</siri:RequestorRef>
<OJPStopEventRequest>
<siri:RequestTimestamp>${sent}</siri:RequestTimestamp>
<siri:MessageIdentifier>${id}</siri:MessageIdentifier>
<Location><PlaceRef><StopPlaceRef>${stop}</StopPlaceRef></PlaceRef><DepArrTime>${when}</DepArrTime></Location>
<Params><NumberOfResults>40</NumberOfResults><StopEventType>departure</StopEventType></Params>
</OJPStopEventRequest>
</siri:ServiceRequest></OJPRequest>
</OJP>`;
}

const post = (body) => new Request('https://proxy.example/', { method: 'POST', body });

/** OJP and the platform, recording what the worker asks. */
function platform({ status = 200, cache = new Map() } = {}) {
  const calls = [];
  let clock = Date.parse('2026-12-14T10:34:00Z');
  const p = {
    calls,
    status,
    tick: (seconds) => (clock += seconds * 1000),
    deps: {
      now: () => clock,
      waitUntil: (promise) => promise,
      fetch: async (url, init) => {
        calls.push({ url, init });
        await new Promise((r) => setTimeout(r, 5)); // let simultaneous requests overlap
        return new Response(p.status === 200 ? `<answer n="${calls.length}"/>` : 'busy', { status: p.status });
      },
      cache: cache && {
        match: async (url) => {
          const e = cache.get(url);
          return e ? new Response(e.body, { headers: e.headers }) : undefined;
        },
        put: async (url, res) => {
          cache.set(url, { body: await res.text(), headers: Object.fromEntries(res.headers) });
        },
      },
    },
  };
  return p;
}

beforeEach(resetForTests);

test('adds the key, which the app no longer sends, and passes the answer on', async () => {
  const p = platform();
  const res = await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  assert.equal(res.status, 200);
  assert.equal(await res.text(), '<answer n="1"/>');
  assert.equal(res.headers.get('X-Takto-Cache'), 'MISS');
  assert.equal(p.calls[0].url, UPSTREAM);
  assert.equal(p.calls[0].init.headers.Authorization, 'Bearer secret-key');
  assert.match(p.calls[0].init.body, /<StopPlaceRef>ch:1:sloid:6960<\/StopPlaceRef>/);
});

test('phones asking for the same stop within 30 s share one request, whatever second their "now" is', async () => {
  const p = platform();
  await handle(post(stopEvent('ch:1:sloid:6960', '2026-12-14T10:33:05Z', '2026-12-14T10:34:05Z', 'Sto-7')), env, p.deps);
  p.tick(20);
  const res = await handle(post(stopEvent('ch:1:sloid:6960', '2026-12-14T10:33:41.9Z', '2026-12-14T10:34:41Z', 'Sto-2')), env, p.deps);
  assert.equal(res.headers.get('X-Takto-Cache'), 'HIT');
  assert.equal(p.calls.length, 1);
  p.tick(15); // 35 s after the first: expired
  await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  assert.equal(p.calls.length, 2);
});

test('other stops, times and languages are other answers', async () => {
  const p = platform();
  await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  await handle(post(stopEvent('ch:1:sloid:3000')), env, p.deps);
  await handle(post(stopEvent('ch:1:sloid:6960', '2026-12-14T17:00:00Z')), env, p.deps);
  await handle(post(stopEvent('ch:1:sloid:6960').replace('<siri:Language>de', '<siri:Language>fr')), env, p.deps);
  assert.equal(p.calls.length, 4);
});

test('simultaneous equal requests make one call', async () => {
  const p = platform({ cache: null });
  const answers = await Promise.all([1, 2, 3].map(() => handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps)));
  assert.equal(p.calls.length, 1);
  for (const a of answers) assert.equal(a.status, 200);
});

test("another instance finds the answer in the data centre's cache", async () => {
  const shared = new Map();
  const p = platform({ cache: shared });
  await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  resetForTests(); // a fresh Worker instance: empty memory, same data centre
  p.tick(10);
  const res = await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  assert.equal(res.headers.get('X-Takto-Cache'), 'HIT');
  assert.equal(p.calls.length, 1);
});

test('when OJP refuses (429), a recent answer stands in; without one the refusal is passed on', async () => {
  const p = platform();
  await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  p.status = 429;
  p.tick(60);
  const stale = await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  assert.equal(stale.status, 200);
  assert.equal(stale.headers.get('X-Takto-Cache'), 'STALE');
  assert.equal(await stale.text(), '<answer n="1"/>');
  p.tick(STALE); // too old to stand in
  const refused = await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  assert.equal(refused.status, 429);
  const other = await handle(post(stopEvent('ch:1:sloid:3000')), env, p.deps);
  assert.equal(other.status, 429);
});

test('failed answers are not cached', async () => {
  const p = platform({ status: 500 });
  await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  p.status = 200;
  const res = await handle(post(stopEvent('ch:1:sloid:6960')), env, p.deps);
  assert.equal(res.headers.get('X-Takto-Cache'), 'MISS');
  assert.equal(p.calls.length, 2);
});

test('only the requests the app makes, and only small ones', async () => {
  const p = platform();
  const trip = stopEvent('x').replaceAll('OJPStopEventRequest', 'OJPTripRequest');
  assert.equal((await handle(post(trip), env, p.deps)).status, 400);
  assert.equal((await handle(post('hello'), env, p.deps)).status, 400);
  const many = stopEvent('x').replace('<NumberOfResults>40', '<NumberOfResults>5000');
  assert.equal((await handle(post(many), env, p.deps)).status, 400);
  assert.equal((await handle(post(stopEvent('x') + ' '.repeat(20000)), env, p.deps)).status, 413);
  assert.equal((await handle(new Request('https://proxy.example/'), env, p.deps)).status, 405);
  assert.equal(p.calls.length, 0);
});

test('browsers may call it (web version)', async () => {
  const res = await handle(new Request('https://proxy.example/', { method: 'OPTIONS' }), env, platform().deps);
  assert.equal(res.status, 204);
  assert.equal(res.headers.get('Access-Control-Allow-Origin'), '*');
});

test('without the secret it says so instead of calling OJP without a key', async () => {
  const p = platform();
  const res = await handle(post(stopEvent('x')), {}, p.deps);
  assert.equal(res.status, 500);
  assert.equal(p.calls.length, 0);
});

test('normalize: only timestamps, ids and the seconds of the departure time', () => {
  const a = normalize(stopEvent('s', '2026-12-14T10:33:17.123Z', '2026-12-14T10:34:17Z', 'Sto-1'));
  const b = normalize(stopEvent('s', '2026-12-14T10:33:59Z', '2026-12-14T11:00:00Z', 'Sto-9'));
  assert.equal(a, b);
  assert.match(a, /<DepArrTime>2026-12-14T10:33:00Z<\/DepArrTime>/);
  assert.equal(requestType(a), 'OJPStopEventRequest');
});

/** OJP plus Takto's own server at ORIGIN, which answers [origin] ('ok', a status, 'slow' or 'down'). */
const ORIGIN = 'https://takto-origin.example/';
function withOrigin(origin) {
  const p = platform();
  const ojp = p.deps.fetch;
  p.origin = [];
  p.deps.fetch = async (url, init) => {
    if (!url.startsWith(ORIGIN)) return ojp(url, init);
    p.origin.push(init);
    if (origin === 'down') throw new TypeError('connection refused');
    if (origin === 'slow') {
      await new Promise((resolve, reject) => {
        const t = setTimeout(resolve, 500);
        init.signal.addEventListener('abort', () => (clearTimeout(t), reject(new Error('aborted'))));
      });
    }
    const status = typeof origin === 'number' ? origin : 200;
    return new Response(status === 200 ? '<own/>' : 'no', { status });
  };
  return p;
}
const originEnv = { ...env, ORIGIN_URL: ORIGIN, ORIGIN_SECRET: 'between-us', ORIGIN_TIMEOUT_MS: '50' };

test('with an own server, boards come from it, with the shared secret and without the OJP key', async () => {
  const p = withOrigin('ok');
  const res = await handle(post(stopEvent('ch:1:sloid:3000')), originEnv, p.deps);
  assert.equal(await res.text(), '<own/>');
  assert.equal(res.headers.get('X-Takto-Source'), 'origin');
  assert.equal(p.calls.length, 0);
  assert.equal(p.origin[0].headers['X-Takto-Secret'], 'between-us');
  assert.equal(p.origin[0].headers.Authorization, undefined);
  // and it is cached like OJP's answers
  const again = await handle(post(stopEvent('ch:1:sloid:3000')), originEnv, p.deps);
  assert.equal(again.headers.get('X-Takto-Cache'), 'HIT');
  assert.equal(p.origin.length, 1);
});

for (const [what, origin] of [['refuses', 404], ['has no live data', 503], ['is too slow', 'slow'], ['is down', 'down']]) {
  test(`when the own server ${what}, OJP answers`, async () => {
    const p = withOrigin(origin);
    const res = await handle(post(stopEvent('ch:1:sloid:3000')), originEnv, p.deps);
    assert.equal(await res.text(), '<answer n="1"/>');
    assert.equal(res.headers.get('X-Takto-Source'), 'ojp');
    assert.equal(p.origin.length, 1);
    assert.equal(p.calls[0].init.headers.Authorization, 'Bearer secret-key');
  });
}

test('stop search goes to the own server too', async () => {
  const p = withOrigin('ok');
  const search = stopEvent('x').replace(/OJPStopEventRequest/g, 'OJPLocationInformationRequest');
  const res = await handle(post(search), originEnv, p.deps);
  assert.equal(res.headers.get('X-Takto-Source'), 'origin');
  assert.equal(p.origin.length, 1);
  assert.equal(p.calls.length, 0);
});

test('without an own server, everything goes to OJP as before', async () => {
  const p = withOrigin('ok');
  await handle(post(stopEvent('ch:1:sloid:3000')), env, p.deps);
  assert.equal(p.origin.length, 0);
  assert.equal(p.calls.length, 1);
});

test('formations come from the own server and are kept briefly', async () => {
  const p = withOrigin('ok');
  const get = (q) => new Request(`https://proxy.example/formation?${q}`);
  const q = 'journey=ch%3A1%3Asjyid%3A100001%3A712-001&day=2026-12-15';
  let res = await handle(get(q), originEnv, p.deps);
  assert.equal(res.status, 200);
  assert.equal(p.origin.length, 1);
  assert.equal(p.origin[0].headers['X-Takto-Secret'], 'between-us');
  res = await handle(get(q), originEnv, p.deps);
  assert.equal(res.headers.get('X-Takto-Cache'), 'HIT');
  assert.equal(p.origin.length, 1);
  assert.equal((await handle(get('journey=x&day=tomorrow'), originEnv, p.deps)).status, 400);
  assert.equal((await handle(get(q), env, p.deps)).status, 404); // no own server: no formations
  assert.equal(p.calls.length, 0); // never OJP
});

/** A rate-limiting binding allowing [limit] requests per address, counting what it was asked. */
function limiter(limit) {
  const used = new Map();
  return {
    used,
    limit: async ({ key }) => {
      used.set(key, (used.get(key) ?? 0) + 1);
      return { success: used.get(key) <= limit };
    },
  };
}

const from = (ip, body) =>
  new Request('https://proxy.example/', { method: 'POST', body, headers: { 'CF-Connecting-IP': ip } });

test('an address that asks for too many new answers gets 429, cached answers still come', async () => {
  const p = platform();
  const PER_IP = limiter(2);
  const limited = { ...env, PER_IP };
  await handle(from('1.1.1.1', stopEvent('ch:1:sloid:1')), limited, p.deps);
  await handle(from('1.1.1.1', stopEvent('ch:1:sloid:2')), limited, p.deps);
  const third = await handle(from('1.1.1.1', stopEvent('ch:1:sloid:3')), limited, p.deps);
  assert.equal(third.status, 429);
  assert.equal(third.headers.get('Retry-After'), '60');
  assert.equal(p.calls.length, 2);
  // a cache hit is not counted and not refused
  const hit = await handle(from('1.1.1.1', stopEvent('ch:1:sloid:1')), limited, p.deps);
  assert.equal(hit.status, 200);
  assert.equal(hit.headers.get('X-Takto-Cache'), 'HIT');
  assert.equal(PER_IP.used.get('1.1.1.1'), 3);
  // other addresses have their own count
  assert.equal((await handle(from('2.2.2.2', stopEvent('ch:1:sloid:3')), limited, p.deps)).status, 200);
});

test('over the limit, a recent expired answer stands in', async () => {
  const p = platform();
  const limited = { ...env, PER_IP: limiter(1) };
  await handle(from('1.1.1.1', stopEvent('ch:1:sloid:1')), limited, p.deps);
  p.tick(60);
  const res = await handle(from('1.1.1.1', stopEvent('ch:1:sloid:1')), limited, p.deps);
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('X-Takto-Cache'), 'STALE');
});

test('a failing limiter lets requests through', async () => {
  const p = platform();
  const broken = { ...env, PER_IP: { limit: async () => { throw new Error('down'); } } };
  assert.equal((await handle(from('1.1.1.1', stopEvent('ch:1:sloid:1')), broken, p.deps)).status, 200);
});
