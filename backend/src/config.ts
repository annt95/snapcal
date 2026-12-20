export interface Config {
  apiKey: string;
  /** Model ID, only ever read from env so a rename needs no code change. */
  model: string;
  timeoutMs: number;
  devToken: string;
}

export type ConfigResult =
  | { ok: true; config: Config }
  | { ok: false; code: 'disabled' | 'misconfigured' };

export const DEFAULT_TIMEOUT_MS = 45_000;

export type Env = Record<string, string | undefined>;

/**
 * Fail closed: a fresh deploy costs nothing until An sets ESTIMATE_ENABLED=1,
 * and a missing key / model / token is a 500, never a fallback value.
 */
export function readConfig(env: Env): ConfigResult {
  if (env['ESTIMATE_ENABLED'] !== '1') return { ok: false, code: 'disabled' };
  const apiKey = env['GEMINI_API_KEY'];
  const model = env['GEMINI_MODEL'];
  const devToken = env['PROXY_DEV_TOKEN'];
  if (!apiKey || !model || !devToken) return { ok: false, code: 'misconfigured' };
  const raw = Number(env['GEMINI_TIMEOUT_MS']);
  const timeoutMs =
    Number.isFinite(raw) && raw > 0 ? Math.floor(raw) : DEFAULT_TIMEOUT_MS;
  return { ok: true, config: { apiKey, model, timeoutMs, devToken } };
}
