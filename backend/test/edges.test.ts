import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readConfig, DEFAULT_TIMEOUT_MS } from '../src/config.js';
import { createEstimateHandler } from '../src/handler.js';
import { GOOD_ENV, IP, TOKEN, USER, item, jpeg, makeDeps, okResponse, post } from './helpers.js';

const OUT = { is_food: true, confidence: 'high', items: [item('Rice')] };
const code = async (r: Response): Promise<string> =>
  ((await r.json()) as { error: { code: string } }).error.code;

function streamed(chunks: Uint8Array[], headers: Record<string, string> = {}): Request {
  let i = 0;
  const body = new ReadableStream<Uint8Array>({
    pull(c) {
      if (i < chunks.length) c.enqueue(chunks[i++]!);
      else c.close();
    },
  });
  return new Request('https://proxy.test/api/estimate', {
    method: 'POST',
    headers: {
      'content-type': 'image/jpeg',
      'x-snapcal-dev-token': TOKEN,
      'x-snapcal-user': USER,
      'x-vercel-forwarded-for': IP,
      ...headers,
    },
    body,
    duplex: 'half',
  });
}

test('chunked body over the cap without Content-Length => 413, upstream untouched', async () => {
  const { deps, calls } = makeDeps(() => okResponse(OUT));
  const first = jpeg(600_000);
  const res = await createEstimateHandler(deps)(streamed([first, jpeg(600_000)]));
  assert.equal(res.status, 413);
  assert.equal(await code(res), 'payload_too_large');
  assert.equal(calls.length, 0);
});

test('a lying small Content-Length does not bypass the cap', async () => {
  const { deps, calls } = makeDeps(() => okResponse(OUT));
  const res = await createEstimateHandler(deps)(
    streamed([jpeg(700_000), jpeg(700_000)], { 'content-length': '10' }),
  );
  assert.ok(res.status === 413 || res.status === 400);
  assert.equal(calls.length, 0);
});

test('unauthorised caller gets 401 before the body is read or Gemini called', async () => {
  const { deps, calls } = makeDeps(() => okResponse(OUT));
  const res = await createEstimateHandler(deps)(post(jpeg(2_000_000), { token: 'nope' }));
  assert.equal(res.status, 401);
  assert.equal(calls.length, 0);
});

test('Content-Type is case-insensitive', async () => {
  const { deps } = makeDeps(() => okResponse(OUT));
  const res = await createEstimateHandler(deps)(post(jpeg(), { type: 'IMAGE/JPEG' }));
  assert.equal(res.status, 200);
});

test('no candidates, empty parts, thought-only parts => 502 bad_model_output', async () => {
  const bodies: unknown[] = [
    {},
    { candidates: [] },
    { candidates: [{ finishReason: 'STOP', content: { parts: [] } }] },
    { candidates: [{ finishReason: 'STOP', content: { parts: [{ text: '{}', thought: true }] } }] },
    { candidates: [{ finishReason: 'STOP' }] },
  ];
  for (const b of bodies) {
    const { deps } = makeDeps(() => new Response(JSON.stringify(b)));
    const res = await createEstimateHandler(deps)(post(jpeg()));
    assert.equal(res.status, 502, JSON.stringify(b));
    assert.equal(await code(res), 'bad_model_output');
  }
});

test('markdown-fenced JSON and JSON null from the model => 502 bad_model_output', async () => {
  for (const text of ['```json\n{"is_food":false}\n```', 'null', '[]']) {
    const { deps } = makeDeps(
      () => new Response(JSON.stringify({ candidates: [{ finishReason: 'STOP', content: { parts: [{ text }] } }] })),
    );
    const res = await createEstimateHandler(deps)(post(jpeg()));
    assert.equal(res.status, 502, text);
  }
});

test('non-JSON 200 from upstream => 502 upstream_error', async () => {
  const { deps } = makeDeps(() => new Response('<html>oops</html>', { status: 200 }));
  const res = await createEstimateHandler(deps)(post(jpeg()));
  assert.equal(res.status, 502);
  assert.equal(await code(res), 'upstream_error');
});

test('upstream 401/403/400 map to 502 upstream_error (key problems never leak as 401)', async () => {
  for (const status of [400, 401, 403, 404, 503]) {
    const { deps } = makeDeps(() => new Response('{"error":"key abc"}', { status }));
    const res = await createEstimateHandler(deps)(post(jpeg()));
    assert.equal(res.status, 502, String(status));
    assert.ok(!(await res.text()).includes('abc'));
  }
});

test('failure log still carries token usage and bytes, never the body', async () => {
  const { deps, logs, raw } = makeDeps(() => okResponse(OUT, 'MAX_TOKENS'));
  await createEstimateHandler(deps)(post(jpeg(64)));
  assert.equal(logs[0]!.outcome, 'error');
  assert.equal(logs[0]!.code, 'bad_model_output');
  assert.equal(logs[0]!.bytes, 64);
  assert.equal(logs[0]!.thoughtsTokens, 50);
  assert.ok(!raw[0]!.includes('Rice'));
});

test('config: invalid or non-positive GEMINI_TIMEOUT_MS falls back to the default', () => {
  for (const v of ['abc', '0', '-5', '', undefined]) {
    const r = readConfig({ ...GOOD_ENV, GEMINI_TIMEOUT_MS: v });
    assert.ok(r.ok);
    if (r.ok) assert.equal(r.config.timeoutMs, DEFAULT_TIMEOUT_MS, String(v));
  }
  const ok = readConfig({ ...GOOD_ENV, GEMINI_TIMEOUT_MS: '1500.9' });
  if (ok.ok) assert.equal(ok.config.timeoutMs, 1500);
});

test('config: timeout defaults to 30 s and is clamped to 1000..45000', () => {
  assert.equal(DEFAULT_TIMEOUT_MS, 30_000);
  const t = (v: string) => {
    const r = readConfig({ ...GOOD_ENV, GEMINI_TIMEOUT_MS: v });
    assert.ok(r.ok);
    return r.ok ? r.config.timeoutMs : -1;
  };
  assert.equal(t('5'), 1000);
  assert.equal(t('999999'), 45_000);
  assert.equal(t('20000'), 20_000);
});

test('empty-string env values count as missing', () => {
  for (const k of ['GEMINI_API_KEY', 'GEMINI_MODEL', 'PROXY_DEV_TOKEN']) {
    const r = readConfig({ ...GOOD_ENV, [k]: '' });
    assert.ok(!r.ok && r.code === 'misconfigured', k);
  }
});

test('auth wins over disabled: unauthenticated caller cannot learn the proxy is off', async () => {
  const { deps } = makeDeps(() => okResponse(OUT), { ...GOOD_ENV, ESTIMATE_ENABLED: '0' });
  const res = await createEstimateHandler(deps)(post(jpeg(), { token: null }));
  assert.equal(res.status, 401);
  const authed = await createEstimateHandler(deps)(post(jpeg()));
  assert.equal(authed.status, 503);
});

test('model name with unsafe characters is encoded in the URL path', async () => {
  const { deps, calls } = makeDeps(() => okResponse(OUT), { ...GOOD_ENV, GEMINI_MODEL: 'a/b?x=1' });
  await createEstimateHandler(deps)(post(jpeg()));
  assert.ok(calls[0]!.url.includes('a%2Fb%3Fx%3D1:generateContent'));
});
