/**
 * The only thing quota.ts needs from a counter store: run a Lua script
 * atomically. Kept this small so the Upstash client is one plain `fetch`.
 */
export interface Store {
  eval(script: string, keys: string[], args: number[]): Promise<unknown>;
}

export const STORE_TIMEOUT_MS = 2_000;

/**
 * Upstash Redis REST API: the whole command is a JSON array POSTed to the
 * database URL (https://upstash.com/docs/redis/features/restapi). Errors are
 * thrown without the URL, token or response body, so nothing can leak to a log.
 */
export function createUpstashStore(
  fetchImpl: typeof fetch,
  url: string,
  token: string,
  timeoutMs: number = STORE_TIMEOUT_MS,
): Store {
  return {
    async eval(script, keys, args) {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), timeoutMs);
      try {
        const res = await fetchImpl(url, {
          method: 'POST',
          headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
          body: JSON.stringify(['EVAL', script, keys.length, ...keys, ...args]),
          signal: controller.signal,
        });
        if (!res.ok) throw new Error('store_http');
        const body: unknown = await res.json();
        if (typeof body !== 'object' || body === null || !('result' in body)) {
          throw new Error('store_reply');
        }
        return body.result;
      } finally {
        clearTimeout(timer);
      }
    },
  };
}
