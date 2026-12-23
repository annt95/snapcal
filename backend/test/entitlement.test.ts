import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { MAX_TIMEOUT_MS, readConfig } from '../src/config.js';
import {
  FREE_CACHE_MS, PRO_CACHE_MS, REVENUECAT_TIMEOUT_MS,
  LOOKUP_SCRIPT, REMEMBER_SCRIPT, STALE_PRO_MS, STALE_SCRIPT, readRevenueCatConfig,
} from '../src/entitlement.js';
import { createEstimateHandler } from '../src/handler.js';
import { STORE_TIMEOUT_MS } from '../src/store.js';
import {
  GOOD_ENV, IP, USER, item, jpeg, makeDeps, okResponse, post,
} from './helpers.js';

const RC_KEY = 'sk_testSecret789';
const RC_ENV = {
  ...GOOD_ENV,
  REVENUECAT_SECRET_KEY: RC_KEY,
  REVENUECAT_PROJECT_ID: 'proj1ab2c3d4',
  REVENUECAT_ENTITLEMENT_ID: 'entla1b2c3d4e5',
};
const NOW = Date.UTC(2026, 0, 15, 12);
const OUT = { is_food: true, confidence: 'high', items: [item('Rice')] };

const active = (expires?: unknown, id: unknown = 'entla1b2c3d4e5'): Response =>
  Response.json({
    object: 'list',
    items: [{ object: 'customer.active_entitlement', entitlement_id: id, expires_at: expires }],
    next_page: null,
  });
const none = (): Response => Response.json({ object: 'list', items: [], next_page: null });
const pro = (): Response => active(NOW + 86_400_000);

function setup(
  revenueCat: (url: string, init: RequestInit) => Response | Promise<Response> = pro,
  env: Record<string, string | undefined> = {},
) {
  const clock = { now: NOW };
  const rc: Array<{ url: string; init: RequestInit }> = [];
  const made = makeDeps(
    ({ url, init }) => {
      if (!url.startsWith('https://api.revenuecat.com/')) return okResponse(OUT);
      rc.push({ url, init });
      return revenueCat(url, init);
    },
    { ...RC_ENV, ...env },
  );
  made.store.now = () => clock.now;
  const handler = createEstimateHandler({ ...made.deps, now: () => clock.now });
  const scan = async (opts: Parameters<typeof post>[1] = {}): Promise<number> =>
    (await handler(post(jpeg(), opts))).status;
  /** The daily limit the last reservation used. */
  const limit = (): number | undefined =>
    made.store.calls.filter((c) => c.args.length === 7).at(-1)?.args[0];
  return { ...made, handler, clock, rc, scan, limit };
}

test('the request: v2 active entitlements, escaped ID, secret key, GET', async () => {
  const s = setup();
  await s.scan();
  assert.equal(
    s.rc[0]!.url,
    'https://api.revenuecat.com/v2/projects/proj1ab2c3d4/customers/' +
      `${encodeURIComponent(USER)}/active_entitlements`,
  );
  assert.equal(s.rc[0]!.init.method, undefined);
  assert.equal((s.rc[0]!.init.headers as Record<string, string>)['authorization'], `Bearer ${RC_KEY}`);
});

test('who is Pro', async () => {
  const cases: Array<[string, () => Response, 'pro' | 'free', string | undefined]> = [
    ['active', pro, 'pro', undefined],
    ['lifetime, null expiry', () => active(null), 'pro', undefined],
    ['lifetime, no expiry', () => active(), 'pro', undefined],
    ['grace: listed, date ahead', () => active(NOW + 1), 'pro', undefined],
    ['expired', () => active(NOW - 1), 'free', undefined],
    ['expires now', () => active(NOW), 'free', undefined],
    ['other entitlement', () => active(null, 'entlother'), 'free', undefined],
    ['lookup key is not the ID', () => active(null, 'pro'), 'free', undefined],
    ['nothing active', none, 'free', undefined],
    ['unknown customer', () => new Response('{}', { status: 404 }), 'free', 'not_found'],
    ['no items', () => Response.json({ object: 'list' }), 'free', 'malformed'],
    ['null body', () => Response.json(null), 'free', 'malformed'],
    ['null item', () => Response.json({ items: [null] }), 'free', 'malformed'],
    ['string expiry', () => active('2099-01-01'), 'free', 'malformed'],
    ['not JSON', () => new Response('<html>'), 'free', 'malformed'],
    ['401', () => new Response('x', { status: 401 }), 'free', 'auth'],
    ['403', () => new Response('x', { status: 403 }), 'free', 'auth'],
    ['429', () => new Response('x', { status: 429 }), 'free', 'rate_limited'],
    ['500', () => new Response('x', { status: 500 }), 'free', 'http'],
    ['503', () => new Response('x', { status: 503 }), 'free', 'http'],
    ['network', () => {
      throw new TypeError('fetch failed');
    }, 'free', 'http'],
  ];
  for (const [name, reply, plan, flag] of cases) {
    const s = setup(reply);
    assert.equal(await s.scan(), 200, name);
    assert.equal(s.limit(), plan === 'pro' ? 8 : 2, name);
    assert.equal(s.logs[0]!.plan, plan === 'pro' ? 'pro' : undefined, name);
    assert.equal(s.logs[0]!.entitlement, flag, name);
  }
});

test('a slow RevenueCat is aborted after 2 s: free, not cached', async (t) => {
  t.mock.timers.enable({ apis: ['setTimeout'] });
  const s = setup((_url, init) => new Promise((_resolve, reject) => {
    init.signal!.addEventListener('abort', () => reject(new DOMException('aborted', 'AbortError')));
  }));
  const pending = s.scan();
  while (s.rc.length === 0) await new Promise((r) => setImmediate(r));
  t.mock.timers.tick(REVENUECAT_TIMEOUT_MS);
  assert.equal(await pending, 200);
  assert.equal(s.logs[0]!.entitlement, 'timeout');
  assert.equal(s.limit(), 2);
  assert.equal(s.store.plans.size, 0);
});

test('Pro gets 8 a day and 150 a month, free gets 2', async () => {
  const env = { IP_ATTEMPTS_PER_DAY: '1000', DAILY_SPEND_CAP_USD: '1000' };
  const s = setup(() => active(null), env);
  for (let day = 1; day <= 19; day++) {
    s.clock.now = Date.UTC(2026, 1, day);
    for (let i = 0; i < (day === 19 ? 6 : 8); i++) assert.equal(await s.scan(), 200);
    if (day === 1) assert.equal(await s.scan(), 429);
  }
  assert.equal(await s.scan(), 429);
  assert.equal(s.logs.at(-1)!.limit, 'month');

  const free = setup(none);
  assert.deepEqual([await free.scan(), await free.scan(), await free.scan()], [200, 200, 429]);
});

test('Pro is cached 10 minutes, then asked again', async () => {
  let down = false;
  const s = setup(() => (down ? new Response('x', { status: 500 }) : active(null)));
  await s.scan();
  down = true;
  s.clock.now += PRO_CACHE_MS - 1;
  await s.scan();
  assert.equal(s.rc.length, 1);
  assert.equal(s.limit(), 8);
  s.clock.now += 1;
  await s.scan();
  assert.equal(s.rc.length, 2);
  assert.equal(s.limit(), 8);
});

/** A user seen as Pro once, then `reply` instead of an answer. */
async function seenPro(reply: () => Response, expires: number | null = null) {
  const state = { reply: (): Response => active(expires) };
  const s = setup(() => state.reply());
  await s.scan();
  state.reply = reply;
  s.clock.now += PRO_CACHE_MS;
  return { ...s, state };
}

const fail = (status: number) => (): Response => new Response('x', { status });

test('the last Pro answer stands when RevenueCat cannot be asked, for 24 h', async () => {
  for (const [reply, flag] of [
    [fail(429), 'rate_limited'],
    [fail(500), 'http'],
    [fail(401), 'auth'],
    [() => new Response('<html>'), 'malformed'],
    [() => {
      throw new TypeError('fetch failed');
    }, 'http'],
  ] as const) {
    const s = await seenPro(reply);
    await s.scan();
    assert.equal(s.limit(), 8, flag);
    assert.deepEqual(
      [s.logs[1]!.plan, s.logs[1]!.entitlement, s.logs[1]!.stalePro],
      ['pro', flag, true],
    );
    s.clock.now = NOW + STALE_PRO_MS - 1;
    await s.scan();
    assert.equal(s.limit(), 8, flag);
    s.clock.now = NOW + STALE_PRO_MS;
    await s.scan();
    assert.equal(s.limit(), 2, flag);
  }
});

test('a timeout also falls back to the last Pro answer', async (t) => {
  let hang = false;
  const s = setup((_url, init) => (!hang ? active(null) : new Promise((_resolve, reject) => {
    init.signal!.addEventListener('abort', () => reject(new DOMException('aborted', 'AbortError')));
  })));
  await s.scan();
  hang = true;
  s.clock.now += PRO_CACHE_MS;
  t.mock.timers.enable({ apis: ['setTimeout'] });
  const pending = s.scan();
  while (s.rc.length === 1) await new Promise((r) => setImmediate(r));
  t.mock.timers.tick(REVENUECAT_TIMEOUT_MS);
  assert.equal(await pending, 200);
  assert.equal(s.limit(), 8);
  assert.deepEqual([s.logs[1]!.entitlement, s.logs[1]!.stalePro], ['timeout', true]);
});

test('an IP out of lookups keeps its known Pro users', async () => {
  const s = setup((url) => (url.includes('made-up') ? none() : active(null)), {
    IP_ATTEMPTS_PER_DAY: '2',
    FREE_SCANS_PER_DAY: '8',
  });
  await s.scan();
  await s.scan({ user: 'made-up-1' });
  s.clock.now += PRO_CACHE_MS;
  // The reservation's own IP limit refuses the scan; the plan is still Pro.
  await s.scan();
  assert.equal(s.limit(), 8);
  assert.deepEqual([s.logs[2]!.entitlement, s.logs[2]!.stalePro], ['ip_limit', true]);
  await s.scan({ user: 'made-up-2' });
  assert.equal(s.logs[3]!.stalePro, undefined);
  assert.equal(s.rc.length, 2);
});

test('the last Pro answer never passes the expiry', async () => {
  const s = await seenPro(fail(429), NOW + 3600_000);
  s.clock.now = NOW + 3600_000 - 1;
  await s.scan();
  assert.equal(s.limit(), 8);
  s.clock.now += 1;
  await s.scan();
  assert.equal(s.limit(), 2);
});

test('a real "not Pro" answer forgets the last Pro answer', async () => {
  for (const [name, reply] of [
    ['revoked', none],
    ['expired', () => active(NOW)],
    ['404', fail(404)],
  ] as const) {
    const s = await seenPro(reply);
    await s.scan();
    assert.equal(s.limit(), 2, name);
    assert.equal(s.store.stale.size, 0, name);
    s.state.reply = fail(429);
    s.clock.now += FREE_CACHE_MS;
    await s.scan();
    assert.equal(s.limit(), 2, name);
    assert.equal(s.logs[2]!.stalePro, undefined, name);
  }
});

test('never seen as Pro, or the store failing: free', async () => {
  const unknown = setup(fail(429));
  await unknown.scan();
  assert.equal(unknown.limit(), 2);

  for (const script of [LOOKUP_SCRIPT, STALE_SCRIPT]) {
    const s = await seenPro(fail(429));
    s.store.failing = (x) => x === script;
    assert.equal(await s.scan(), 200);
    assert.equal(s.limit(), 2);
    assert.equal(s.logs[1]!.stalePro, undefined);
  }
});

test('an expiry sooner than the cache ends the cache with it', async () => {
  const s = setup(() => active(NOW + 5_000));
  await s.scan();
  assert.equal(s.store.calls.find((c) => c.script === REMEMBER_SCRIPT)!.args[1], 5_000);
  s.clock.now += 5_000;
  await s.scan();
  assert.equal(s.rc.length, 2);
  assert.equal(s.limit(), 2);
});

test('free is cached 1 minute, so a purchase takes effect soon', async () => {
  let bought = false;
  const s = setup(() => (bought ? pro() : none()));
  await s.scan();
  bought = true;
  s.clock.now += FREE_CACHE_MS - 1;
  await s.scan();
  assert.equal(s.limit(), 2);
  s.clock.now += 1;
  await s.scan();
  assert.equal(s.limit(), 8);
  assert.equal(s.rc.length, 2);
});

test('a failing cache never fails the scan', async () => {
  const write = setup();
  write.store.failing = (script) => script === REMEMBER_SCRIPT;
  assert.equal(await write.scan(), 200);
  assert.equal(write.limit(), 8);

  const read = setup();
  read.store.failing = (script) => script === LOOKUP_SCRIPT;
  assert.equal(await read.scan(), 200);
  assert.equal(read.rc.length, 0, 'no unbounded lookups');
  assert.equal(read.logs[0]!.entitlement, 'store');
  assert.equal(read.limit(), 2);
});

test('missing or wrong RevenueCat env: scanning works, everyone free, no lookup', async () => {
  const cases: Array<[string, string | undefined]> = [
    ['REVENUECAT_SECRET_KEY', undefined],
    ['REVENUECAT_SECRET_KEY', 'goog_publicSdkKey'],
    ['REVENUECAT_PROJECT_ID', undefined],
    ['REVENUECAT_PROJECT_ID', '../x'],
    ['REVENUECAT_ENTITLEMENT_ID', undefined],
    ['REVENUECAT_ENTITLEMENT_ID', 'pro'],
  ];
  for (const [name, value] of cases) {
    assert.equal(readRevenueCatConfig({ ...RC_ENV, [name]: value }), undefined);
    const s = setup(pro, { [name]: value });
    assert.equal(await s.scan(), 200, name);
    assert.equal(s.rc.length, 0, name);
    assert.equal(s.limit(), 2, name);
    assert.equal(s.logs[0]!.entitlement, 'unconfigured', name);
  }
});

test('a client claiming Pro is ignored', async () => {
  const s = setup(none);
  const req = post(jpeg(), { query: '?plan=pro' });
  req.headers.set('x-snapcal-plan', 'pro');
  await s.handler(req);
  assert.equal(s.limit(), 2);
});

test('requests refused by the cheap checks cost no lookup', async () => {
  const s = setup();
  await s.scan({ token: 'nope' });
  await s.scan({ type: 'image/png' });
  await s.scan({ user: null });
  await s.handler(post(new Uint8Array([1, 2, 3, 4])));
  assert.equal(s.rc.length, 0);
  assert.equal(s.store.calls.length, 0);
});

test('a flood of made-up IDs from one IP reaches RevenueCat at most 60 times', async () => {
  const s = setup(() => new Response('{}', { status: 404 }), { DAILY_SPEND_CAP_USD: '1000' });
  const statuses = await Promise.all(
    Array.from({ length: 200 }, (_, i) => s.scan({ user: `made-up-${i}` })),
  );
  assert.equal(s.rc.length, 60);
  assert.equal(statuses.filter((x) => x === 200).length, 60);
  assert.equal(s.logs.filter((l) => l.entitlement === 'ip_limit').length, 140);
  await s.scan({ user: 'made-up-other', ip: '198.51.100.1' });
  assert.equal(s.rc.length, 61);
});

test('no ID, IP, key or response body in the logs or the store', async () => {
  for (const reply of [
    pro,
    () => new Response(`secret-body ${USER}`),
    () => new Response(`secret-body ${USER}`, { status: 500 }),
  ]) {
    const s = setup(reply);
    await s.scan();
    const seen = JSON.stringify([s.store.calls.map((c) => [c.keys, c.args]), s.raw]);
    for (const bad of [USER, '0123456789abcdef', IP, RC_KEY, 'secret-body', 'entla1b2c3d4e5']) {
      assert.ok(!seen.includes(bad), `leaked ${bad}`);
    }
  }
});

test('the worst case of every call still ends before maxDuration', () => {
  const vercel = JSON.parse(readFileSync(join(process.cwd(), 'vercel.json'), 'utf8')) as {
    functions: Record<string, { maxDuration: number }>;
  };
  const worst = 4 * STORE_TIMEOUT_MS + REVENUECAT_TIMEOUT_MS + MAX_TIMEOUT_MS;
  assert.ok(worst <= (vercel.functions['api/estimate.ts']!.maxDuration - 5) * 1000);
  assert.ok(readConfig(RC_ENV).ok);
});

function planSwitch() {
  const state = { pro: false, gemini: 200 };
  const clock = { now: NOW };
  const made = makeDeps(({ url }) => {
    if (url.startsWith('https://api.revenuecat.com/')) return state.pro ? active(null) : none();
    return state.gemini === 200 ? okResponse(OUT) : new Response('x', { status: state.gemini });
  }, RC_ENV);
  made.store.now = () => clock.now;
  const handler = createEstimateHandler({ ...made.deps, now: () => clock.now });
  const scan = async (): Promise<number> => (await handler(post(jpeg()))).status;
  /** [user day count, user month count] */
  const used = (): number[] =>
    [':2026-01-15', ':2026-01'].map((end) =>
      [...made.store.values]
        .filter(([k]) => k.startsWith('q:user:') && k.endsWith(end))
        .reduce((sum, [, v]) => sum + v, 0),
    );
  return { ...made, state, clock, scan, used };
}

test('buying Pro after 2 free scans gives 6 more the same day', async () => {
  const s = planSwitch();
  assert.deepEqual([await s.scan(), await s.scan(), await s.scan()], [200, 200, 429]);
  s.state.pro = true;
  s.clock.now += FREE_CACHE_MS;
  for (let i = 0; i < 6; i++) assert.equal(await s.scan(), 200, `pro scan ${i + 1}`);
  assert.equal(await s.scan(), 429);
  // The free scans count against the day, not the Pro month.
  assert.deepEqual(s.used(), [8, 6]);
});

test('a refund gives back the counters of the plan that reserved', async () => {
  const s = planSwitch();
  await s.scan();
  s.state.gemini = 500;
  assert.notEqual(await s.scan(), 200);
  assert.deepEqual(s.used(), [1, 0], 'free: day only');

  s.state.pro = true;
  s.clock.now += FREE_CACHE_MS;
  assert.notEqual(await s.scan(), 200);
  assert.deepEqual(s.used(), [1, 0], 'failed Pro scan keeps the earlier free one');
  s.state.gemini = 200;
  await s.scan();
  assert.deepEqual(s.used(), [2, 1]);

  s.state.pro = false;
  s.clock.now += PRO_CACHE_MS;
  s.state.gemini = 500;
  // Already at the free limit: refused, so nothing to give back.
  assert.equal(await s.scan(), 429);
  assert.deepEqual(s.used(), [2, 1]);
});

test('a failed lookup is not cached: the next scan asks again', async () => {
  for (const status of [401, 403, 423, 429, 500]) {
    let calls = 0;
    const s = setup(() => (calls++ === 0 ? new Response('x', { status }) : active(null)));
    await s.scan();
    assert.equal(s.store.plans.size, 0, `${status}`);
    await s.scan();
    assert.equal(s.rc.length, 2, `${status}`);
    assert.equal(s.limit(), 8, `${status}`);
  }
  const bad = setup(() => Response.json({ items: 'x' }));
  await bad.scan();
  assert.equal(bad.store.plans.size, 0, 'malformed');
});

test('both Pro copies are bounded by their maximum and by the expiry', async () => {
  const minute = 60_000;
  const cases: Array<[string, number | null, number, number]> = [
    ['5 s', 5_000, 5_000, 5_000],
    ['10 min', 10 * minute, PRO_CACHE_MS, 10 * minute],
    ['just over 10 min', 10 * minute + 1, PRO_CACHE_MS, 10 * minute + 1],
    ['1 h', 60 * minute, PRO_CACHE_MS, 60 * minute],
    ['24 h less 1 ms', STALE_PRO_MS - 1, PRO_CACHE_MS, STALE_PRO_MS - 1],
    ['30 days', 30 * STALE_PRO_MS, PRO_CACHE_MS, STALE_PRO_MS],
    ['lifetime', null, PRO_CACHE_MS, STALE_PRO_MS],
  ];
  for (const [name, left, cache, stale] of cases) {
    const s = setup(() => active(left === null ? null : NOW + left));
    await s.scan();
    const write = s.store.calls.find((c) => c.script === REMEMBER_SCRIPT)!;
    assert.deepEqual(write.args, [1, cache, stale], name);
  }
});
