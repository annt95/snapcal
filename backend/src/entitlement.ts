import { DAY_TTL_S, keyedHash, type Identity, type Plan, type QuotaConfig } from './quota.js';
import type { Store } from './store.js';

export interface RevenueCatConfig {
  secretKey: string;
  projectId: string;
  /** RevenueCat's internal ID (`entl…`), not the lookup key `pro`. */
  entitlementId: string;
}

/**
 * undefined = not set up: everyone is free, scanning still works, so the proxy
 * can ship before RevenueCat exists. The shapes are checked because each likely
 * paste mistake (the public SDK key, or `pro` as the entitlement) would
 * otherwise make nobody Pro without any sign of it.
 */
export function readRevenueCatConfig(
  env: Record<string, string | undefined>,
): RevenueCatConfig | undefined {
  const secretKey = env['REVENUECAT_SECRET_KEY'] ?? '';
  const projectId = env['REVENUECAT_PROJECT_ID'] ?? '';
  const entitlementId = env['REVENUECAT_ENTITLEMENT_ID'] ?? '';
  const valid =
    /^sk_[A-Za-z0-9]+$/.test(secretKey) &&
    /^[A-Za-z0-9]{1,255}$/.test(projectId) &&
    /^entl[A-Za-z0-9]+$/.test(entitlementId);
  return valid ? { secretKey, projectId, entitlementId } : undefined;
}

export const REVENUECAT_TIMEOUT_MS = 2_000;
export const PRO_CACHE_MS = 10 * 60_000;
/** Short, so a purchase takes effect soon. */
export const FREE_CACHE_MS = 60_000;
/**
 * The last Pro answer outlives the cache for this long, for when RevenueCat
 * cannot be asked: anyone rotating IDs and addresses can push it into its rate
 * limit, which must not drop paying users to free.
 */
export const STALE_PRO_MS = 24 * 3600_000;

/** Why the answer may not be RevenueCat's. A fixed list: it goes to the log. */
export type EntitlementFlag =
  | 'unconfigured'
  | 'store'
  | 'ip_limit'
  | 'not_found'
  | 'auth'
  | 'rate_limited'
  | 'http'
  | 'timeout'
  | 'malformed';

export interface PlanAnswer {
  plan: Plan;
  flag?: EntitlementFlag;
  /** Pro from the last known answer, because `flag` kept us from a fresh one. */
  stalePro?: true;
}

// The cached answer, or else one lookup taken from the IP's daily budget, in one
// step: the reservation that counts attempts runs after the lookup, so without
// this a flood of made-up IDs would all reach RevenueCat.
// An IP over budget gets the last Pro answer in the same step: many users can
// share one address.
// KEYS: cached answer, IP lookups today, last Pro answer. ARGV: lookup limit, TTL.
export const LOOKUP_SCRIPT = `
local hit = redis.call('GET', KEYS[1])
if hit then return hit end
if tonumber(redis.call('GET', KEYS[2]) or '0') >= tonumber(ARGV[1]) then
  if redis.call('EXISTS', KEYS[3]) == 1 then return 'ip_stale' end
  return 'ip'
end
redis.call('INCR', KEYS[2])
redis.call('EXPIRE', KEYS[2], ARGV[2])
return 'miss'
`;

// Only ever run with a real answer from RevenueCat, so "not Pro" (refund,
// revoke, expiry, unknown) also forgets the last Pro answer.
// KEYS: cached answer, last Pro answer. ARGV: 1 = pro, cache ms, last-answer ms.
export const REMEMBER_SCRIPT = `
if ARGV[1] == '1' then
  redis.call('SET', KEYS[1], 'pro', 'PX', ARGV[2])
  redis.call('SET', KEYS[2], 'pro', 'PX', ARGV[3])
else
  redis.call('SET', KEYS[1], 'free', 'PX', ARGV[2])
  redis.call('DEL', KEYS[2])
end
return 'ok'
`;

// KEYS: last Pro answer.
export const STALE_SCRIPT = `
return redis.call('EXISTS', KEYS[1])
`;

type Fetched =
  | { ok: true; pro: false; flag?: 'not_found' }
  /** `expiresAt` null = lifetime. */
  | { ok: true; pro: true; expiresAt: number | null }
  | { ok: false; flag: 'auth' | 'rate_limited' | 'http' | 'timeout' | 'malformed' };

/** undefined = not the documented shape. */
function readActive(body: unknown, entitlementId: string, nowMs: number): Fetched | undefined {
  const items = (body as { items?: unknown } | null)?.items;
  if (!Array.isArray(items)) return undefined;
  for (const item of items) {
    const { entitlement_id: id, expires_at: expires } = (item ?? {}) as Record<string, unknown>;
    if (typeof id !== 'string') return undefined;
    if (id !== entitlementId) continue;
    if (expires === undefined || expires === null) return { ok: true, pro: true, expiresAt: null };
    if (typeof expires !== 'number') return undefined;
    // RevenueCat calls a grace period active
    // (https://www.revenuecat.com/docs/subscription-guidance/how-grace-periods-work);
    // our own clock still has the last word on the date it sends.
    if (expires > nowMs) return { ok: true, pro: true, expiresAt: expires };
  }
  return { ok: true, pro: false };
}

// v2, not v1: v1's GET subscriber creates the customer it is asked about, so
// made-up IDs would fill the project. This one is read only, answers 404 for an
// unknown ID and needs `customer_information:customers:read`
// (https://www.revenuecat.com/docs/api-v2/customer/resources).
async function askRevenueCat(
  fetchImpl: typeof fetch,
  rc: RevenueCatConfig,
  userId: string,
  now: () => number,
): Promise<Fetched> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), REVENUECAT_TIMEOUT_MS);
  try {
    const res = await fetchImpl(
      `https://api.revenuecat.com/v2/projects/${rc.projectId}/customers/${encodeURIComponent(userId)}/active_entitlements`,
      { headers: { authorization: `Bearer ${rc.secretKey}` }, signal: controller.signal },
    );
    // Also what a wrong project ID gives, hence the flag.
    if (res.status === 404) return { ok: true, pro: false, flag: 'not_found' };
    if (res.status === 401 || res.status === 403) return { ok: false, flag: 'auth' };
    // https://www.revenuecat.com/docs/api-v2 (rate limits)
    if (res.status === 429) return { ok: false, flag: 'rate_limited' };
    if (res.status !== 200) return { ok: false, flag: 'http' };
    return readActive(await res.json(), rc.entitlementId, now()) ?? { ok: false, flag: 'malformed' };
  } catch (e) {
    if (controller.signal.aborted) return { ok: false, flag: 'timeout' };
    // Never keep `e`: a JSON error quotes the response body.
    return { ok: false, flag: e instanceof SyntaxError ? 'malformed' : 'http' };
  } finally {
    clearTimeout(timer);
  }
}

/**
 * The server's own answer to "is this user Pro". Never throws. Only RevenueCat
 * makes anyone Pro: when it cannot be asked, its last answer stands, and with
 * no such answer (or no store) the user is free.
 */
export async function resolvePlan(
  deps: { fetch: typeof fetch; store: Store; now: () => number },
  rc: RevenueCatConfig | undefined,
  q: QuotaConfig,
  who: Identity,
): Promise<PlanAnswer> {
  if (!rc) return { plan: 'free', flag: 'unconfigured' };
  const answerKey = `q:plan:${keyedHash(q, 'user', who.userId)}`;
  const staleKey = `q:pro:${keyedHash(q, 'user', who.userId)}`;
  const day = new Date(deps.now()).toISOString().slice(0, 10); // UTC
  let cached: unknown;
  try {
    cached = await deps.store.eval(
      LOOKUP_SCRIPT,
      [answerKey, `q:lookup:${keyedHash(q, 'ip', who.ip)}:${day}`, staleKey],
      [q.ipPerDay, DAY_TTL_S],
    );
  } catch {
    // No lookup either: without the counter nothing would bound it.
    return { plan: 'free', flag: 'store' };
  }
  if (cached === 'pro' || cached === 'free') return { plan: cached };
  if (cached === 'ip') return { plan: 'free', flag: 'ip_limit' };
  if (cached === 'ip_stale') return { plan: 'pro', flag: 'ip_limit', stalePro: true };
  if (cached !== 'miss') return { plan: 'free', flag: 'store' };

  const got = await askRevenueCat(deps.fetch, rc, who.userId, deps.now);
  if (!got.ok) {
    try {
      if ((await deps.store.eval(STALE_SCRIPT, [staleKey], [])) === 1) {
        return { plan: 'pro', flag: got.flag, stalePro: true };
      }
    } catch {
      // A failing store never makes anyone Pro.
    }
    return { plan: 'free', flag: got.flag };
  }
  // Neither copy of a Pro answer may outlast the entitlement.
  const left =
    got.pro && got.expiresAt !== null ? Math.ceil(got.expiresAt - deps.now()) : STALE_PRO_MS;
  const ttl = got.pro ? Math.min(PRO_CACHE_MS, left) : FREE_CACHE_MS;
  if (ttl > 0) {
    try {
      await deps.store.eval(
        REMEMBER_SCRIPT,
        [answerKey, staleKey],
        [got.pro ? 1 : 0, ttl, Math.min(STALE_PRO_MS, left)],
      );
    } catch {
      // Costs another lookup next time; an old Pro answer stays at most 24 h.
    }
  }
  if (got.pro) return { plan: 'pro' };
  return got.flag ? { plan: 'free', flag: got.flag } : { plan: 'free' };
}
