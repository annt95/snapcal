import { readRevenueCatConfig, type RevenueCatConfig } from './entitlement.js';
import { readQuotaConfig, type QuotaConfig } from './quota.js';
import { MIN_TOKEN_SECRET_LENGTH } from './session.js';

export interface Config {
  apiKey: string;
  /** Model ID, only ever read from env so a rename needs no code change. */
  model: string;
  timeoutMs: number;
  /** ESTIMATE_ENABLED=1. Checked by the handler after auth, so callers cannot probe it. */
  enabled: boolean;
  /** Verifies the session tokens of `/api/session`. */
  tokenSecret?: string;
  /** Only set with ALLOW_DEV_TOKEN=1: for An's debug builds, never for public ones. */
  devToken?: string;
  quota: QuotaConfig;
  /** Absent = not set up: everyone is on the free plan. */
  revenueCat?: RevenueCatConfig;
}

export type ConfigResult =
  | { ok: true; config: Config }
  | { ok: false; code: 'misconfigured' };

export const DEFAULT_TIMEOUT_MS = 30_000;
export const MIN_TIMEOUT_MS = 1_000;
/**
 * Stays under maxDuration 60 s in vercel.json, so the function lives long enough
 * to refund and settle: four store calls (plan lookup, plan cache, reserve,
 * settle) and one RevenueCat call at 2 s each, plus this, is 55 s.
 */
export const MAX_TIMEOUT_MS = 45_000;

export type Env = Record<string, string | undefined>;

/**
 * Fail closed: a deploy costs nothing until An sets ESTIMATE_ENABLED=1 (the
 * handler answers 503 disabled), and a missing key / model / store, no way to
 * authorise a caller or a
 * bad limit is a 500, never a fallback value.
 */
export function readConfig(env: Env): ConfigResult {
  const apiKey = env['GEMINI_API_KEY'];
  const model = env['GEMINI_MODEL'];
  const tokenSecret = env['PROXY_TOKEN_SECRET'] || undefined;
  const allowDev = env['ALLOW_DEV_TOKEN'] === '1';
  const devToken = allowDev ? env['PROXY_DEV_TOKEN'] || undefined : undefined;
  const quota = readQuotaConfig(env);
  if (!apiKey || !model || !quota) return { ok: false, code: 'misconfigured' };
  const weak = tokenSecret !== undefined && tokenSecret.length < MIN_TOKEN_SECRET_LENGTH;
  if (weak || (allowDev && !devToken) || (!tokenSecret && !devToken)) {
    return { ok: false, code: 'misconfigured' };
  }
  const raw = Number(env['GEMINI_TIMEOUT_MS']);
  const timeoutMs =
    Number.isFinite(raw) && raw > 0
      ? Math.min(MAX_TIMEOUT_MS, Math.max(MIN_TIMEOUT_MS, Math.floor(raw)))
      : DEFAULT_TIMEOUT_MS;
  const enabled = env['ESTIMATE_ENABLED'] === '1';
  const revenueCat = readRevenueCatConfig(env);
  return {
    ok: true,
    config: { apiKey, model, timeoutMs, enabled, tokenSecret, devToken, quota, revenueCat },
  };
}
