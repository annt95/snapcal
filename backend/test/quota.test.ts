import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { readConfig } from '../src/config.js';
import { STATUS } from '../src/errors.js';
import { createEstimateHandler, authorize, type Deps } from '../src/handler.js';
import {
  DAY_TTL_S, FINISH_SCRIPT, MONTH_TTL_S, RESERVE_SCRIPT, readQuotaConfig,
} from '../src/quota.js';
import { createUpstashStore } from '../src/store.js';
import { FakeStore } from './fakeStore.js';
import {
  GOOD_ENV, HASH_SECRET, IP, KEY, STORE_TOKEN, STORE_URL, TOKEN, USER,
  item, jpeg, makeDeps, okResponse, post,
} from './helpers.js';

const OUT = { is_food: true, confidence: 'high', items: [item('Rice')] };
const ok = (): Response => okResponse(OUT);
const RESERVED = 8000 * 2 + 4096 * 12;
const ACTUAL = 1200 * 2 + (300 + 50) * 12;
const DAY = Date.UTC(2026, 0, 31, 23, 59, 59);

function setup(
  env: Record<string, string | undefined> = {},
  respond: () => Response | Promise<Response> = ok,
  plan: 'free' | 'pro' = 'free',
) {
  const made = makeDeps(respond, { ...GOOD_ENV, ...env });
  const clock = { now: DAY };
  const deps: Deps = {
    ...made.deps,
    now: () => clock.now,
    authorize: async (req, cfg) => {
      const auth = await authorize(req, cfg, 0);
      return auth.ok ? { ok: true, plan } : auth;
    },
  };
  const handler = createEstimateHandler(deps);
  const scan = async (opts: Parameters<typeof post>[1] = {}): Promise<[number, string]> => {
    const res = await handler(post(jpeg(), opts));
    const body = (await res.json()) as { error?: { code: string }; status?: string };
    return [res.status, body.error?.code ?? body.status ?? ''];
  };
  return { ...made, clock, scan };
}

const OK: [number, string] = [200, 'ok'];
const QUOTA: [number, string] = [429, 'quota_exceeded'];
const DISABLED: [number, string] = [503, 'disabled'];
const otherUser = (n: number): string => `other-user-${n}`;

test('free: 2 a day, the third is refused without calling Gemini', async () => {
  const s = setup();
  assert.deepEqual(await s.scan(), OK);
  assert.deepEqual(await s.scan(), OK);
  assert.deepEqual(await s.scan(), QUOTA);
  assert.equal(s.calls.length, 2);
  assert.equal(s.logs[2]!.limit, 'day');
  assert.deepEqual(await s.scan({ user: otherUser(1) }), OK);
});

test('pro: 8 a day and 150 a month; only pro writes a month counter', async () => {
  const s = setup({ IP_ATTEMPTS_PER_DAY: '1000', DAILY_SPEND_CAP_USD: '1000' }, ok, 'pro');
  for (let i = 0; i < 8; i++) assert.deepEqual(await s.scan(), OK);
  assert.deepEqual(await s.scan(), QUOTA);
  assert.equal(s.logs.at(-1)!.limit, 'day');

  // 150 = 18 full days of 8, then 6 on the 19th.
  for (let day = 1; day <= 18; day++) {
    s.clock.now = Date.UTC(2026, 1, day);
    for (let i = 0; i < 8; i++) assert.deepEqual(await s.scan(), OK);
  }
  s.clock.now = Date.UTC(2026, 1, 19);
  for (let i = 0; i < 6; i++) assert.deepEqual(await s.scan(), OK);
  assert.deepEqual(await s.scan(), QUOTA);
  assert.equal(s.logs.at(-1)!.limit, 'month');
  s.clock.now = Date.UTC(2026, 2, 1);
  assert.deepEqual(await s.scan(), OK);

  const free = setup();
  await free.scan();
  assert.ok(![...free.store.values.keys()].some((k) => /:\d{4}-\d{2}$/.test(k)));
});

test('a new UTC day starts new counters', async () => {
  const s = setup({ FREE_SCANS_PER_DAY: '1' });
  assert.deepEqual(await s.scan(), OK);
  assert.deepEqual(await s.scan(), QUOTA);
  s.clock.now = DAY + 1000;
  assert.deepEqual(await s.scan(), OK);
  assert.equal(s.store.get('q:spend:2026-01-31'), ACTUAL);
  assert.equal(s.store.get('q:spend:2026-02-01'), ACTUAL);
});

test('IP limit counts every attempt, across users, and failures are not given back', async () => {
  const s = setup({ IP_ATTEMPTS_PER_DAY: '3' }, () => new Response('x', { status: 500 }));
  for (let i = 0; i < 3; i++) assert.equal((await s.scan({ user: otherUser(i) }))[0], 502);
  assert.deepEqual(await s.scan({ user: otherUser(3) }), QUOTA);
  assert.equal(s.logs.at(-1)!.limit, 'ip');
  assert.equal(s.calls.length, 3);
  assert.equal((await s.scan({ ip: '2001:db8::1' }))[0], 502);
});

test('parallel requests on the last slot: exactly one passes', async () => {
  for (const env of [
    { FREE_SCANS_PER_DAY: '1' },
    { IP_ATTEMPTS_PER_DAY: '1' },
    { DAILY_SPEND_CAP_USD: String(RESERVED / 1e6), FREE_SPEND_SHARE: '1' },
  ]) {
    const s = setup(env);
    const results = await Promise.all(Array.from({ length: 10 }, () => s.scan()));
    assert.equal(results.filter(([status]) => status === 200).length, 1, JSON.stringify(env));
    assert.equal(s.calls.length, 1);
  }
});

test('spend cap: the reservation must fit, otherwise 503 disabled for everyone', async () => {
  const fits = setup({ DAILY_SPEND_CAP_USD: String(RESERVED / 1e6), FREE_SPEND_SHARE: '1' });
  assert.deepEqual(await fits.scan(), OK);
  assert.deepEqual(await fits.scan({ user: otherUser(1), ip: '198.51.100.1' }), DISABLED);
  assert.equal(fits.logs.at(-1)!.limit, 'spend');
  assert.equal(fits.calls.length, 1);

  const short = setup({ DAILY_SPEND_CAP_USD: String((RESERVED - 1) / 1e6), FREE_SPEND_SHARE: '1' });
  assert.deepEqual(await short.scan(), DISABLED);
  assert.equal(short.calls.length, 0);
  assert.equal(short.store.values.size, 0, 'a refused scan writes nothing');
});

test('free scans stop at their share of the cap; Pro may use all of it', async () => {
  // 70% of the cap is exactly one reservation, then one micro-USD less.
  for (const [cap, free] of [
    [Math.ceil(RESERVED / 0.7), OK],
    [Math.floor(RESERVED / 0.7) - 1, DISABLED],
  ] as const) {
    const env = { DAILY_SPEND_CAP_USD: String(cap / 1e6) };
    const s = setup(env);
    assert.deepEqual(await s.scan(), free);
    assert.deepEqual(await setup(env, ok, 'pro').scan(), OK);
  }

  const env = { DAILY_SPEND_CAP_USD: String(RESERVED / 1e6) };
  const pro = setup(env, ok, 'pro');
  assert.deepEqual(await pro.scan(), OK, 'Pro may spend up to the whole cap');
  const free = setup(env);
  assert.deepEqual(await free.scan(), DISABLED);
  assert.equal(free.logs.at(-1)!.limit, 'spend');
  assert.equal(free.store.values.size, 0);
});

test('FREE_SPEND_SHARE is 0..1, anything else is misconfigured', () => {
  const free = (share?: string) =>
    readQuotaConfig({ ...GOOD_ENV, FREE_SPEND_SHARE: share })?.freeSpendCapMicroUsd;
  assert.equal(free(undefined), 7_000_000);
  assert.equal(free('0'), 0);
  assert.equal(free('0.5'), 5_000_000);
  assert.equal(free('1'), 10_000_000);
  for (const bad of ['1.1', '2', '-0.1', '', '70%', '.7', 'all']) {
    assert.equal(free(bad), undefined, bad);
  }
});

test('prices come from env', async () => {
  const s = setup({ PRICE_IN_PER_MTOK: '0.5', PRICE_OUT_PER_MTOK: '3' });
  await s.scan();
  assert.equal(s.store.get('q:spend'), 1200 * 0.5 + 350 * 3);
});

test('refund and settle per outcome', async () => {
  const noUsage = { candidates: [{ finishReason: 'STOP', content: { parts: [{ text: 'x' }] } }] };
  const abort = (): Response => {
    throw new DOMException('aborted', 'AbortError');
  };
  const cases: Array<[string, () => Response, number, number]> = [
    // name, upstream, user scans left counted, spend
    ['estimate', ok, 1, ACTUAL],
    ['not_food', () => okResponse({ is_food: false, confidence: 'low', items: [] }), 0, ACTUAL],
    ['bad output with usage', () => okResponse(OUT, 'MAX_TOKENS'), 0, ACTUAL],
    ['unrecognised with usage', () => okResponse(OUT, 'SAFETY'), 0, ACTUAL],
    ['bad output, no usage', () => new Response(JSON.stringify(noUsage)), 0, RESERVED],
    ['timeout', abort, 0, RESERVED],
    ['upstream 429', () => new Response('x', { status: 429 }), 0, 0],
    ['upstream 500', () => new Response('x', { status: 500 }), 0, 0],
    ['network error', () => {
      throw new TypeError('fetch failed');
    }, 0, RESERVED],
    ['non-JSON 200', () => new Response('<html>'), 0, RESERVED],
  ];
  for (const [name, upstream, userCount, spend] of cases) {
    const s = setup({}, upstream);
    await s.scan();
    assert.equal(s.store.get('q:user', '2026-01-31'), userCount, name);
    assert.equal(s.store.get('q:ip'), 1, name);
    assert.equal(s.store.get('q:spend'), spend, name);
    assert.ok(s.store.calls.filter((c) => c.script === FINISH_SCRIPT).length <= 1, name);
  }
});

test('pro refund gives back both the day and the month', async () => {
  const s = setup({}, () => new Response('x', { status: 500 }), 'pro');
  await s.scan();
  assert.equal(s.store.get('q:user', ':2026-01-31'), 0);
  assert.deepEqual(s.store.calls[1]!.args, [2, -RESERVED]);
});

test('every key has a TTL: 48 h for days, 35 days for the pro month', async () => {
  const s = setup({}, ok, 'pro');
  await s.scan();
  assert.equal(s.store.ttls.size, 4);
  for (const [key, ttl] of s.store.ttls) {
    assert.equal(ttl, /:\d{4}-\d{2}$/.test(key) ? MONTH_TTL_S : DAY_TTL_S, key);
  }
});

test('a failing refund / settle never turns a good estimate into an error', async () => {
  const s = setup();
  s.store.failing = (script) => script === FINISH_SCRIPT;
  assert.deepEqual(await s.scan(), OK);
  assert.equal(s.logs[0]!.settleFailed, true);
  assert.equal(s.store.calls.length, 2, 'no retry');
});

test('store down or a strange reply => 503 disabled, no Gemini call', async () => {
  const down = setup();
  down.store.failing = () => true;
  assert.deepEqual(await down.scan(), DISABLED);
  assert.equal(down.calls.length, 0);
  assert.equal(down.logs[0]!.limit, 'store');

  const odd = setup();
  odd.store.eval = async () => null;
  assert.deepEqual(await odd.scan(), DISABLED);
  assert.equal(odd.calls.length, 0);
});

test('junk requests are refused before anything is reserved', async () => {
  const s = setup();
  const bad: Array<Parameters<typeof post>[1]> = [
    { token: 'nope' },
    { type: 'image/png' },
    { user: null },
    { user: 'short' },
    { user: 'x'.repeat(101) },
    { user: 'has space in it' },
    { user: 'slash/inside-id' },
    { ip: null },
    { ip: 'not-an-ip' },
  ];
  for (const opts of bad) await s.scan(opts);
  assert.equal(s.store.calls.length, 0);
  assert.equal(s.calls.length, 0);

  assert.deepEqual(await s.scan({ user: null }), [400, 'bad_request']);
  assert.deepEqual(await s.scan({ user: 'x'.repeat(8) }), OK);
  assert.deepEqual(await s.scan({ user: 'x'.repeat(100) }), OK);
});

test('disabled, over-size and non-JPEG requests reserve nothing', async () => {
  const off = setup({ ESTIMATE_ENABLED: '0' });
  assert.deepEqual(await off.scan(), DISABLED);
  assert.equal(off.store.calls.length, 0);

  const s = makeDeps(ok);
  const handler = createEstimateHandler(s.deps);
  await handler(post(jpeg(1_048_577)));
  await handler(post(new Uint8Array([1, 2, 3, 4])));
  await handler(post(new Uint8Array(0)));
  assert.equal(s.store.calls.length, 0);
});

test('client claims of Pro are ignored', async () => {
  const s = makeDeps(ok);
  const req = post(jpeg(), { query: '?plan=pro' });
  req.headers.set('x-snapcal-plan', 'pro');
  await createEstimateHandler(s.deps)(req);
  assert.equal(s.store.calls[0]!.args[0], 2);
  assert.equal(s.store.calls[0]!.args[1], -1);
});

test('neither the store nor the logs see a raw user ID, IP or secret', async () => {
  const s = setup();
  s.store.failing = (script) => script === FINISH_SCRIPT;
  await s.scan();
  const seen = JSON.stringify([s.store.calls.map((c) => [c.keys, c.args]), s.raw]);
  for (const bad of [USER, '0123456789abcdef', IP, HASH_SECRET, STORE_TOKEN, STORE_URL, KEY, TOKEN]) {
    assert.ok(!seen.includes(bad), `leaked ${bad}`);
  }
  const keys = s.store.calls[0]!.keys;
  assert.match(keys[0]!, /^q:user:[0-9a-f]{64}:2026-01-31$/);
  assert.match(keys[2]!, /^q:ip:[0-9a-f]{64}:2026-01-31$/);

  const other = setup({ QUOTA_HASH_SECRET: 'another-secret-0123456789' });
  await other.scan();
  assert.notEqual(other.store.calls[0]!.keys[0], keys[0]);
});

test('defaults match the decided limits', () => {
  const q = readQuotaConfig(GOOD_ENV)!;
  assert.deepEqual(
    [q.freePerDay, q.proPerDay, q.proPerMonth, q.ipPerDay, q.spendCapMicroUsd, q.priceIn, q.priceOut],
    [2, 8, 150, 60, 10_000_000, 2, 12],
  );
});

test('a bad or missing quota env is misconfigured, never unlimited', () => {
  const limits = [
    'FREE_SCANS_PER_DAY', 'PRO_SCANS_PER_DAY', 'PRO_SCANS_PER_MONTH', 'IP_ATTEMPTS_PER_DAY',
    'DAILY_SPEND_CAP_USD', 'PRICE_IN_PER_MTOK', 'PRICE_OUT_PER_MTOK',
  ];
  const cases: Array<[string, string | undefined]> = [
    ...limits.flatMap((k) =>
      ['', ' ', 'abc', '-1', 'Infinity', '1e9', '0x10'].map((v): [string, string] => [k, v]),
    ),
    ['FREE_SCANS_PER_DAY', '2.5'],
    ['PRICE_IN_PER_MTOK', '0'],
    ['PRICE_OUT_PER_MTOK', '0.0'],
    ['KV_REST_API_URL', undefined],
    ['KV_REST_API_URL', 'http://store.test.invalid'],
    ['KV_REST_API_TOKEN', undefined],
    ['QUOTA_HASH_SECRET', undefined],
    ['QUOTA_HASH_SECRET', 'too-short'],
  ];
  for (const [k, v] of cases) {
    const r = readConfig({ ...GOOD_ENV, [k]: v });
    assert.ok(!r.ok && r.code === 'misconfigured', `${k}=${v}`);
  }
});

test('the UPSTASH_* names work when the KV_* names are absent', () => {
  const q = readQuotaConfig({
    ...GOOD_ENV,
    KV_REST_API_URL: undefined,
    KV_REST_API_TOKEN: undefined,
    UPSTASH_REDIS_REST_URL: STORE_URL,
    UPSTASH_REDIS_REST_TOKEN: STORE_TOKEN,
  });
  assert.equal(q?.storeUrl, STORE_URL);
});

test('Upstash request shape: EVAL as a JSON array, token only in the header', async () => {
  const seen: Array<{ url: string; init: RequestInit }> = [];
  const store = createUpstashStore(
    (async (url: string, init: RequestInit) => {
      seen.push({ url, init });
      return new Response(JSON.stringify({ result: 'ok' }));
    }) as unknown as typeof fetch,
    STORE_URL,
    STORE_TOKEN,
  );
  assert.equal(await store.eval(RESERVE_SCRIPT, ['a', 'b'], [1, -1]), 'ok');
  const { url, init } = seen[0]!;
  assert.equal(url, STORE_URL);
  assert.equal(init.method, 'POST');
  assert.equal((init.headers as Record<string, string>)['authorization'], `Bearer ${STORE_TOKEN}`);
  assert.deepEqual(JSON.parse(String(init.body)), ['EVAL', RESERVE_SCRIPT, 2, 'a', 'b', 1, -1]);
});

test('Upstash errors and timeouts throw without leaking the URL or token', async () => {
  const hang = (_: string, init: RequestInit): Promise<Response> =>
    new Promise((_resolve, reject) => {
      init.signal?.addEventListener('abort', () => reject(new DOMException('aborted', 'AbortError')));
    });
  const replies = [
    async () => new Response('{"error":"ERR"}', { status: 400 }),
    async () => new Response('{"error":"ERR"}'),
    async () => new Response('not json'),
    hang,
  ];
  for (const reply of replies) {
    const store = createUpstashStore(reply as unknown as typeof fetch, STORE_URL, STORE_TOKEN, 20);
    await assert.rejects(store.eval(FINISH_SCRIPT, [], []), (e: Error) => {
      return !e.message.includes(STORE_TOKEN) && !e.message.includes('store.test');
    });
  }
});

test('without an injected store the handler reserves and settles over fetch', async () => {
  const commands: string[] = [];
  const { deps } = makeDeps(({ url, init }) => {
    if (url !== STORE_URL) return ok();
    commands.push((JSON.parse(String(init.body)) as string[])[0]!);
    return new Response(JSON.stringify({ result: 'ok' }));
  });
  delete deps.store;
  const res = await createEstimateHandler(deps)(post(jpeg()));
  assert.equal(res.status, 200);
  assert.deepEqual(commands, ['EVAL', 'EVAL']);
});

test('boundaries: the 60th attempt from an IP passes, the 61st is refused', async () => {
  const s = setup({ DAILY_SPEND_CAP_USD: '1000' });
  for (let i = 0; i < 60; i++) assert.deepEqual(await s.scan({ user: otherUser(i) }), OK);
  assert.deepEqual(await s.scan({ user: otherUser(60) }), QUOTA);
  assert.equal(s.logs.at(-1)!.limit, 'ip');
});

test('boundaries: after a settle, the next reservation may fill the cap to the micro-USD', async () => {
  for (const [cap, second] of [
    [ACTUAL + RESERVED, OK],
    [ACTUAL + RESERVED - 1, DISABLED],
  ] as const) {
    const s = setup({ DAILY_SPEND_CAP_USD: String(cap / 1e6), FREE_SPEND_SHARE: '1' });
    assert.deepEqual(await s.scan(), OK);
    assert.deepEqual(await s.scan(), second, String(cap));
  }
});

test('a limit of 0 refuses every scan', async () => {
  for (const [env, plan, expected] of [
    [{ FREE_SCANS_PER_DAY: '0' }, 'free', QUOTA],
    [{ PRO_SCANS_PER_DAY: '0' }, 'pro', QUOTA],
    [{ PRO_SCANS_PER_MONTH: '0' }, 'pro', QUOTA],
    [{ IP_ATTEMPTS_PER_DAY: '0' }, 'free', QUOTA],
    [{ DAILY_SPEND_CAP_USD: '0' }, 'free', DISABLED],
  ] as const) {
    const s = setup(env, ok, plan);
    assert.deepEqual(await s.scan(), expected, JSON.stringify(env));
    assert.equal(s.calls.length, 0);
  }
});

test('reserve before midnight, settle after: only the reserving day and month change', async () => {
  for (const [name, upstream, counted, spend] of [
    ['estimate', ok, 1, ACTUAL],
    ['upstream 500', () => new Response('x', { status: 500 }), 0, 0],
  ] as const) {
    let clock: { now: number } | undefined;
    const s = setup(
      {},
      () => {
        clock!.now = DAY + 1000; // 2026-02-01: new day and new month
        return upstream();
      },
      'pro',
    );
    clock = s.clock;
    await s.scan();
    assert.equal(s.store.get('q:user', ':2026-01-31'), counted, name);
    assert.equal(s.store.get('q:spend:2026-01-31'), spend, name);
    assert.ok(![...s.store.values.keys()].some((k) => k.includes('2026-02')), name);
    const month = [...s.store.values].find(([k]) => /:2026-01$/.test(k));
    assert.equal(month?.[1], counted, name);
  }
});

test('partial token usage keeps the whole reservation', async () => {
  const s = setup({}, () =>
    new Response(
      JSON.stringify({ promptFeedback: { blockReason: 'SAFETY' }, usageMetadata: { promptTokenCount: 1200 } }),
    ),
  );
  assert.deepEqual(await s.scan(), [422, 'unrecognised']);
  assert.equal(s.store.get('q:spend'), RESERVED);
  assert.equal(s.store.get('q:user'), 0);
});

test('the contract error table matches the proxy status codes', () => {
  const readme = readFileSync(join(process.cwd(), '..', 'contract', 'estimate', 'README.md'), 'utf8');
  const rows = [...readme.matchAll(/^\| `([a-z_]+)` \| (\d{3}) \|/gm)].map((m) => [m[1], Number(m[2])]);
  assert.deepEqual(Object.fromEntries(rows), STATUS);
});

test('every Gemini 4xx / 5xx releases the money and the scan, not the IP attempt', async () => {
  for (const status of [400, 401, 403, 404, 429, 500, 503]) {
    const s = setup({}, () => new Response('x', { status }));
    await s.scan();
    assert.equal(s.store.get('q:spend'), 0, String(status));
    assert.equal(s.store.get('q:user'), 0, String(status));
    assert.equal(s.store.get('q:ip'), 1, String(status));
    assert.equal(s.logs[0]!.promptTokens, undefined, 'no invented token counts');
  }
});

test('200 unbilled failures from many IPs do not trip the cap', async () => {
  let status = 400;
  const s = setup({ DAILY_SPEND_CAP_USD: String(RESERVED / 1e6), FREE_SPEND_SHARE: '1' }, () =>
    status === 200 ? ok() : new Response('x', { status }),
  );
  for (let i = 0; i < 200; i++) {
    status = i % 2 ? 429 : 400;
    const [got] = await s.scan({ user: otherUser(i), ip: `198.51.100.${i}` });
    assert.notEqual(got, 429);
    assert.equal(s.logs.at(-1)!.limit, undefined);
  }
  status = 200;
  assert.deepEqual(await s.scan(), OK);
});

test('IPv6 counts by /64 however it is written; IPv4-mapped counts as IPv4', async () => {
  const s = setup({ IP_ATTEMPTS_PER_DAY: '1000', DAILY_SPEND_CAP_USD: '1000' });
  const key = async (ip: string): Promise<string> => {
    await s.scan({ ip, user: otherUser(s.store.calls.length) });
    return s.store.calls.filter((c) => c.script === RESERVE_SCRIPT).at(-1)!.keys[2]!;
  };
  const same = async (ips: string[]): Promise<string> => {
    const keys = new Set<string>();
    for (const ip of ips) keys.add(await key(ip));
    assert.equal(keys.size, 1, ips.join(' '));
    return [...keys][0]!;
  };
  const net = await same([
    '2001:db8:1:2::1',
    '2001:DB8:1:2::1',
    '2001:0db8:0001:0002:0000:0000:0000:0001',
    '2001:db8:1:2:ffff:ffff:ffff:ffff',
    '2001:db8:1:2::192.0.2.1',
    '2001:db8:1:2::',
  ]);
  assert.notEqual(await key('2001:db8:1:3::1'), net);
  await same(['2001:db8::1', '2001:db8:0:0:9::']);
  await same(['::1', '::']);
  await same(['fe80::1%eth0', 'fe80::2']);
  const v4 = await same(['203.0.113.7', '::ffff:203.0.113.7', '::FFFF:cb00:7107']);
  assert.notEqual(await key('::ffff:203.0.113.8'), v4);
});
