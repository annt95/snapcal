import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import type { Deps } from '../src/handler.js';
import { devTokenAuthorize } from '../src/handler.js';
import type { LogEvent } from '../src/log.js';
import { FakeStore } from './fakeStore.js';

export const KEY = 'test-gemini-key-123';
export const TOKEN = 'dev-token-abc';
export const MODEL = 'gemini-test-model';
export const STORE_URL = 'https://store.test.invalid';
export const STORE_TOKEN = 'test-store-token-456';
export const HASH_SECRET = 'test-hash-secret-0123456789';
export const USER = '$RCAnonymousID:0123456789abcdef0123456789abcdef';
export const IP = '203.0.113.7';

/** Fixtures live outside backend/ (not deployed); tests run from backend/. */
export function fixture(name: string): unknown {
  return JSON.parse(readFileSync(join(process.cwd(), '..', 'contract', 'estimate', name), 'utf8'));
}

export function jpeg(size = 100): Uint8Array {
  const b = new Uint8Array(size);
  b.set([0xff, 0xd8, 0xff, 0xe0]);
  return b;
}

export const GOOD_ENV = {
  ESTIMATE_ENABLED: '1',
  GEMINI_API_KEY: KEY,
  GEMINI_MODEL: MODEL,
  PROXY_DEV_TOKEN: TOKEN,
  KV_REST_API_URL: STORE_URL,
  KV_REST_API_TOKEN: STORE_TOKEN,
  QUOTA_HASH_SECRET: HASH_SECRET,
};

export interface Call {
  url: string;
  init: RequestInit;
}

export function geminiBody(output: unknown, finishReason = 'STOP'): unknown {
  return {
    candidates: [
      {
        finishReason,
        content: {
          parts: [
            { text: 'internal thoughts', thought: true },
            { text: JSON.stringify(output) },
          ],
        },
      },
    ],
    usageMetadata: { promptTokenCount: 1200, candidatesTokenCount: 300, thoughtsTokenCount: 50 },
  };
}

export function item(name: string, mul = 1): Record<string, unknown> {
  return {
    name,
    grams_low: 100 * mul,
    grams_high: 200 * mul,
    kcal_low: 150 * mul,
    kcal_high: 250 * mul,
    protein_low: 5,
    protein_high: 9,
    carbs_low: 20,
    carbs_high: 30,
    fat_low: 3,
    fat_high: 6,
  };
}

export function makeDeps(
  respond: (call: Call) => Response | Promise<Response>,
  env: Record<string, string | undefined> = GOOD_ENV,
  store: FakeStore = new FakeStore(),
): { deps: Deps; calls: Call[]; logs: LogEvent[]; raw: string[]; store: FakeStore } {
  const calls: Call[] = [];
  const logs: LogEvent[] = [];
  const raw: string[] = [];
  const deps: Deps = {
    fetch: (async (url: string | URL | Request, init?: RequestInit) => {
      const call = { url: String(url), init: init ?? {} };
      calls.push(call);
      return respond(call);
    }) as typeof fetch,
    env,
    log: (e) => {
      logs.push(e);
      raw.push(JSON.stringify(e));
    },
    now: () => 0,
    authorize: devTokenAuthorize,
    store,
  };
  return { deps, calls, logs, raw, store };
}

export function okResponse(output: unknown, finishReason = 'STOP'): Response {
  return new Response(JSON.stringify(geminiBody(output, finishReason)), { status: 200 });
}

export function post(
  body: Uint8Array | string,
  opts: {
    type?: string;
    token?: string | null;
    query?: string;
    user?: string | null;
    ip?: string | null;
  } = {},
): Request {
  const headers: Record<string, string> = { 'content-type': opts.type ?? 'image/jpeg' };
  if (opts.token !== null) headers['x-snapcal-dev-token'] = opts.token ?? TOKEN;
  if (opts.user !== null) headers['x-snapcal-user'] = opts.user ?? USER;
  if (opts.ip !== null) headers['x-vercel-forwarded-for'] = opts.ip ?? IP;
  return new Request(`https://proxy.test/api/estimate${opts.query ?? '?locale=vi'}`, {
    method: 'POST',
    headers,
    body,
  });
}
