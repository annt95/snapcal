import assert from 'node:assert/strict';
import { generateKeyPairSync, verify } from 'node:crypto';
import { test } from 'node:test';
import { createEstimateHandler } from '../src/handler.js';
import { judge, PACKAGE_NAME, requestHashFor } from '../src/integrity.js';
import type { LogEvent } from '../src/log.js';
import { issueSession, verifySession } from '../src/session.js';
import { createSessionHandler, type SessionDeps } from '../src/sessionHandler.js';
import { FakeStore } from './fakeStore.js';
import { GOOD_ENV, IP, jpeg, makeDeps, okResponse, post, USER } from './helpers.js';

const NOW = 1_800_000_000_000;
const SECRET = 'test-token-secret-0123456789abcdef';
const EMAIL = 'proxy@test-project.iam.gserviceaccount.invalid';
const INTEGRITY = 'integrity-token-from-the-device';
const ACCESS = 'google-access-token-789';
const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const PEM = privateKey.export({ type: 'pkcs8', format: 'pem' }).toString();

const ENV = {
  ...GOOD_ENV,
  ALLOW_DEV_TOKEN: undefined,
  PROXY_TOKEN_SECRET: SECRET,
  GOOGLE_SERVICE_ACCOUNT_JSON: JSON.stringify({ client_email: EMAIL, private_key: PEM }),
};

type Payload = Record<string, Record<string, unknown>>;

function verdict(change: (p: Payload) => void = () => {}): Payload {
  const p: Payload = {
    requestDetails: {
      requestPackageName: PACKAGE_NAME,
      requestHash: requestHashFor(USER),
      timestampMillis: String(NOW - 1000),
    },
    appIntegrity: { appRecognitionVerdict: 'PLAY_RECOGNIZED', packageName: PACKAGE_NAME },
    accountDetails: { appLicensingVerdict: 'LICENSED' },
    deviceIntegrity: { deviceRecognitionVerdict: ['MEETS_DEVICE_INTEGRITY'] },
  };
  change(p);
  return p;
}

const json = (body: unknown, status = 200): Response =>
  new Response(JSON.stringify(body), { status });

function setup(
  options: {
    payload?: unknown;
    decode?: () => Response | Promise<Response>;
    oauth?: () => Response;
    env?: Record<string, string | undefined>;
    store?: FakeStore;
  } = {},
) {
  const calls: Array<{ url: string; init: RequestInit }> = [];
  const logs: LogEvent[] = [];
  const store = options.store ?? new FakeStore();
  const deps: SessionDeps = {
    fetch: (async (url: unknown, init?: RequestInit) => {
      calls.push({ url: String(url), init: init ?? {} });
      if (String(url).includes('oauth2')) {
        return options.oauth?.() ?? json({ access_token: ACCESS, expires_in: 3600 });
      }
      return (
        options.decode?.() ?? json({ tokenPayloadExternal: options.payload ?? verdict() })
      );
    }) as typeof fetch,
    env: options.env ?? ENV,
    log: (e) => logs.push(e),
    now: () => NOW,
    store,
  };
  return { handler: createSessionHandler(deps), calls, logs, store };
}

function ask(
  body: string = JSON.stringify({ integrityToken: INTEGRITY }),
  headers: Record<string, string> = {},
): Request {
  return new Request('https://proxy.test/api/session', {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'x-snapcal-user': USER,
      'x-vercel-forwarded-for': IP,
      ...headers,
    },
    body,
  });
}

async function code(res: Response): Promise<string> {
  return ((await res.json()) as { error: { code: string } }).error.code;
}

test('the request hash is the vector the app is built against', () => {
  assert.equal(requestHashFor('snapcal-debug-user'), 'U34g33U6BK27jN7EiuOHiIF_tpGjqKw3VXMGzzi0wGA');
});

test('a good verdict gives a session token for that user', async () => {
  const { handler, calls } = setup();
  const res = await handler(ask());
  assert.equal(res.status, 200);
  const body = (await res.json()) as { token: string; expiresIn: number };
  assert.equal(body.expiresIn, 3600);
  assert.ok(verifySession(SECRET, body.token, USER, NOW));
  assert.ok(!body.token.includes(USER));

  const [oauth, decode] = calls;
  const form = new URLSearchParams(String(oauth!.init.body));
  assert.equal(form.get('grant_type'), 'urn:ietf:params:oauth:grant-type:jwt-bearer');
  const [head, claims, signature] = form.get('assertion')!.split('.') as [string, string, string];
  assert.ok(
    verify('sha256', Buffer.from(`${head}.${claims}`), publicKey, Buffer.from(signature, 'base64url')),
  );
  const parsed = JSON.parse(Buffer.from(claims, 'base64url').toString()) as Record<string, unknown>;
  assert.equal(parsed['iss'], EMAIL);
  assert.equal(parsed['scope'], 'https://www.googleapis.com/auth/playintegrity');
  assert.equal(
    decode!.url,
    `https://playintegrity.googleapis.com/v1/${PACKAGE_NAME}:decodeIntegrityToken`,
  );
  assert.deepEqual(JSON.parse(String(decode!.init.body)), { integrity_token: INTEGRITY });
});

test('the Google access token is reused while it lasts', async () => {
  const { handler, calls } = setup();
  await handler(ask());
  await handler(ask());
  assert.equal(calls.filter((c) => c.url.includes('oauth2')).length, 1);
  assert.equal(calls.length, 3);
});

const REFUSED: Array<[string, (p: Payload) => void]> = [
  ['package', (p) => (p['requestDetails']!['requestPackageName'] = 'com.other.app')],
  ['hash', (p) => (p['requestDetails']!['requestHash'] = requestHashFor('someone-else-id'))],
  ['stale', (p) => (p['requestDetails']!['timestampMillis'] = String(NOW - 5 * 60_000 - 1))],
  ['stale', (p) => (p['requestDetails']!['timestampMillis'] = String(NOW + 61_000))],
  ['stale', (p) => delete p['requestDetails']!['timestampMillis']],
  ['app', (p) => (p['appIntegrity']!['appRecognitionVerdict'] = 'UNRECOGNIZED_VERSION')],
  ['app', (p) => (p['appIntegrity']!['appRecognitionVerdict'] = 'UNEVALUATED')],
  ['app', (p) => (p['appIntegrity']!['packageName'] = 'com.other.app')],
  ['license', (p) => (p['accountDetails']!['appLicensingVerdict'] = 'UNLICENSED')],
  ['license', (p) => (p['accountDetails']!['appLicensingVerdict'] = 'UNEVALUATED')],
  ['device', (p) => (p['deviceIntegrity'] = {})],
  ['device', (p) => (p['deviceIntegrity']!['deviceRecognitionVerdict'] = ['MEETS_BASIC_INTEGRITY'])],
];

test('each failed check of the policy is refused and named in the log', async () => {
  assert.equal(judge(verdict(), USER, NOW), undefined);
  for (const [refusal, change] of REFUSED) {
    const { handler, logs } = setup({ payload: verdict(change) });
    const res = await handler(ask());
    assert.equal(res.status, 403, refusal);
    assert.equal(await code(res), 'integrity_refused');
    assert.equal(logs[0]!.refusal, refusal);
  }
});

test('judge: age limits are inclusive, extra labels pass, empty payloads are refused', () => {
  const at = (ms: number) =>
    verdict((p) => (p['requestDetails']!['timestampMillis'] = String(ms)));
  assert.equal(judge(at(NOW - 5 * 60_000), USER, NOW), undefined);
  assert.equal(judge(at(NOW + 60_000), USER, NOW), undefined);
  assert.equal(judge(at(NOW + 60_001), USER, NOW), 'stale');
  const strong = verdict(
    (p) =>
      (p['deviceIntegrity']!['deviceRecognitionVerdict'] = [
        'MEETS_BASIC_INTEGRITY',
        'MEETS_DEVICE_INTEGRITY',
        'MEETS_STRONG_INTEGRITY',
      ]),
  );
  assert.equal(judge(strong, USER, NOW), undefined);
  // A string that merely contains the label is not a list of labels.
  const text = verdict(
    (p) => (p['deviceIntegrity']!['deviceRecognitionVerdict'] = 'MEETS_DEVICE_INTEGRITY'),
  );
  assert.equal(judge(text, USER, NOW), 'device');
  for (const empty of [undefined, null, {}, [], 'x']) {
    assert.equal(judge(empty, USER, NOW), 'package');
  }
});

test('a replayed token (verdicts cleared by Google) is refused', async () => {
  const cleared = verdict((p) => {
    p['appIntegrity'] = { appRecognitionVerdict: 'UNEVALUATED' };
    p['accountDetails'] = { appLicensingVerdict: 'UNEVALUATED' };
    p['deviceIntegrity'] = {};
  });
  const { handler } = setup({ payload: cleared });
  assert.equal((await handler(ask())).status, 403);
});

test('another user cannot use a captured integrity token', async () => {
  const { handler, logs } = setup();
  const res = await handler(ask(undefined, { 'x-snapcal-user': 'another-user-id' }));
  assert.equal(res.status, 403);
  assert.equal(logs[0]!.refusal, 'hash');
});

test('Google errors fail closed with a safe reason', async () => {
  const cases: Array<[() => Response, number, string]> = [
    [() => json({}, 400), 403, 'rejected'],
    [() => json({}, 403), 500, 'auth'],
    [() => json({}, 429), 503, 'quota'],
    [() => json({}, 500), 502, 'http'],
    [() => new Response('not json', { status: 200 }), 502, 'malformed'],
    [() => json({}), 502, 'malformed'],
    [() => { throw new Error('boom'); }, 502, 'http'],
  ];
  for (const [decode, status, google] of cases) {
    const { handler, logs } = setup({ decode });
    assert.equal((await handler(ask())).status, status, google);
    assert.equal(logs[0]!.google, google);
  }
  const bad = setup({ oauth: () => json({ error: 'invalid_grant' }, 400) });
  assert.equal((await bad.handler(ask())).status, 500);
  assert.equal(bad.calls.length, 1);
});

test('a hanging Google call times out inside maxDuration', async (t) => {
  t.mock.timers.enable({ apis: ['setTimeout'] });
  const logs: LogEvent[] = [];
  let started: () => void;
  const decoding = new Promise<void>((resolve) => (started = resolve));
  const handler = createSessionHandler({
    fetch: (async (url: unknown, init?: RequestInit) => {
      if (String(url).includes('oauth2')) return json({ access_token: ACCESS, expires_in: 3600 });
      return new Promise<Response>((_, reject) => {
        init!.signal!.addEventListener('abort', () => reject(new Error('aborted')));
        started();
      });
    }) as typeof fetch,
    env: ENV,
    log: (e) => logs.push(e),
    now: () => NOW,
    store: new FakeStore(),
  });
  const pending = handler(ask());
  await decoding;
  t.mock.timers.tick(5_000);
  assert.equal((await pending).status, 504);
  assert.equal(logs[0]!.google, 'timeout');
});

test('one address gets a bounded number of decodes a day, atomically', async () => {
  const { handler, calls } = setup({ env: { ...ENV, SESSION_ATTEMPTS_PER_IP_DAY: '2' } });
  const statuses = (await Promise.all([1, 2, 3, 4].map(() => handler(ask())))).map((r) => r.status);
  assert.deepEqual(statuses.sort(), [200, 200, 429, 429]);
  assert.equal(calls.filter((c) => c.url.includes('decodeIntegrityToken')).length, 2);
});

test('store down, switched off, misconfigured or junk: Google is never called', async () => {
  const down = new FakeStore();
  down.failing = () => true;
  const cases: Array<[ReturnType<typeof setup>, Request, number]> = [
    [setup({ store: down }), ask(), 503],
    [setup({ env: { ...ENV, ESTIMATE_ENABLED: undefined } }), ask(), 503],
    [setup({ env: { ...ENV, PROXY_TOKEN_SECRET: 'too-short' } }), ask(), 500],
    [setup({ env: { ...ENV, GOOGLE_SERVICE_ACCOUNT_JSON: '{"client_email":"x"}' } }), ask(), 500],
    [setup(), ask('not json'), 400],
    [setup(), ask('{}'), 400],
    [setup(), ask(undefined, { 'x-snapcal-user': 'x' }), 400],
    [setup(), ask(undefined, { 'content-type': 'text/plain' }), 415],
    [setup(), ask(JSON.stringify({ integrityToken: 'a'.repeat(17_000) })), 413],
  ];
  for (const [s, request, status] of cases) {
    assert.equal((await s.handler(request)).status, status);
    assert.equal(s.calls.length, 0);
  }
});

test('no token, user ID, credential or Google body reaches the log', async () => {
  const secrets = [INTEGRITY, USER, IP, ACCESS, SECRET, EMAIL, 'PRIVATE KEY', 'google-says-this'];
  for (const s of [
    setup(),
    setup({ decode: () => json({ error: 'google-says-this' }, 403) }),
    setup({ decode: () => new Response('google-says-this') }),
    setup({ payload: { requestDetails: { requestPackageName: 'google-says-this' } } }),
  ]) {
    const res = await s.handler(ask());
    const text = JSON.stringify(s.logs) + (res.status === 200 ? '' : await res.text());
    for (const secret of secrets) assert.ok(!text.includes(secret), secret);
  }
});

test('session tokens: tampered, expired, other user and other secret are refused', () => {
  const token = issueSession(SECRET, USER, NOW);
  assert.ok(verifySession(SECRET, token, USER, NOW + 3_599_000));
  assert.ok(!verifySession(SECRET, token, USER, NOW + 3_600_000));
  assert.ok(!verifySession(SECRET, token, 'another-user-id', NOW));
  assert.ok(!verifySession(`${SECRET}x`, token, USER, NOW));
  const [v, exp, user, mac] = token.split('.') as [string, string, string, string];
  for (const forged of [
    `${v}.${Number(exp) + 1}.${user}.${mac}`,
    `v2.${exp}.${user}.${mac}`,
    `${v}.${exp}.${user}.`,
    `${token}x`,
    '',
  ]) {
    assert.ok(!verifySession(SECRET, forged, USER, NOW), forged);
  }
});

function scan(headers: Record<string, string>, env: Record<string, string | undefined> = ENV) {
  const made = makeDeps(() => okResponse({ is_food: false, confidence: 'low', items: [] }), env);
  made.deps.now = () => NOW;
  const request = post(jpeg(), { token: null });
  for (const [k, v] of Object.entries(headers)) request.headers.set(k, v);
  return createEstimateHandler(made.deps)(request);
}

test('/api/estimate accepts a valid session token only for its user', async () => {
  const token = issueSession(SECRET, USER, NOW);
  assert.equal((await scan({ 'x-snapcal-session': token })).status, 200);
  assert.equal(
    (await scan({ 'x-snapcal-session': token, 'x-snapcal-user': 'another-user-id' })).status,
    401,
  );
  const old = issueSession(SECRET, USER, NOW - 3_600_000);
  assert.equal((await scan({ 'x-snapcal-session': old })).status, 401);
  assert.equal((await scan({})).status, 401);
});

test('the dev token is refused unless ALLOW_DEV_TOKEN is 1', async () => {
  const dev = { 'x-snapcal-dev-token': GOOD_ENV.PROXY_DEV_TOKEN };
  for (const allow of [undefined, '0', 'true']) {
    assert.equal((await scan(dev, { ...ENV, ALLOW_DEV_TOKEN: allow })).status, 401);
  }
  assert.equal((await scan(dev, { ...ENV, ALLOW_DEV_TOKEN: '1' })).status, 200);
});

test('no way to authorise anyone, or a weak secret: 500', async () => {
  for (const env of [
    { ...ENV, PROXY_TOKEN_SECRET: undefined },
    { ...ENV, PROXY_TOKEN_SECRET: 'short' },
    { ...ENV, ALLOW_DEV_TOKEN: '1', PROXY_DEV_TOKEN: undefined },
  ]) {
    assert.equal((await scan({}, env)).status, 500);
  }
});

test('IPv6 session calls are counted per /48', async () => {
  const { handler } = setup({ env: { ...ENV, SESSION_ATTEMPTS_PER_IP_DAY: '1' } });
  const from = async (ip: string) =>
    (await handler(ask(undefined, { 'x-vercel-forwarded-for': ip }))).status;
  assert.equal(await from('2001:db8:1:1::1'), 200);
  assert.equal(await from('2001:db8:1:ffff::2'), 429, 'another /64 of the same /48');
  assert.equal(await from('2001:db8:2:1::1'), 200, 'another /48');
});
