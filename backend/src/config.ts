export interface Config {
  apiKey: string;
  /** Model ID, only ever read from env so a rename needs no code change. */
  model: string;
  timeoutMs: number;
  /** ESTIMATE_ENABLED=1. Checked by the handler after auth, so callers cannot probe it. */
  enabled: boolean;
  devToken: string;
}

export type ConfigResult =
  | { ok: true; config: Config }
  | { ok: false; code: 'misconfigured' };

export const DEFAULT_TIMEOUT_MS = 30_000;
export const MIN_TIMEOUT_MS = 1_000;
/** Stays under maxDuration 60 s in vercel.json so the function ends cleanly. */
export const MAX_TIMEOUT_MS = 55_000;

export type Env = Record<string, string | undefined>;

/**
 * Fail closed: a deploy costs nothing until An sets ESTIMATE_ENABLED=1 (the
 * handler answers 503 disabled), and a missing key / model / token is a 500,
 * never a fallback value.
 */
export function readConfig(env: Env): ConfigResult {
  const apiKey = env['GEMINI_API_KEY'];
  const model = env['GEMINI_MODEL'];
  const devToken = env['PROXY_DEV_TOKEN'];
  if (!apiKey || !model || !devToken) return { ok: false, code: 'misconfigured' };
  const raw = Number(env['GEMINI_TIMEOUT_MS']);
  const timeoutMs =
    Number.isFinite(raw) && raw > 0
      ? Math.min(MAX_TIMEOUT_MS, Math.max(MIN_TIMEOUT_MS, Math.floor(raw)))
      : DEFAULT_TIMEOUT_MS;
  const enabled = env['ESTIMATE_ENABLED'] === '1';
  return { ok: true, config: { apiKey, model, timeoutMs, enabled, devToken } };
}
