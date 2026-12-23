import { createHmac } from 'node:crypto';
import { isIP } from 'node:net';
import { MAX_OUTPUT_TOKENS, type Usage } from './gemini.js';
import type { Store } from './store.js';

export type Plan = 'free' | 'pro';

export interface QuotaConfig {
  storeUrl: string;
  storeToken: string;
  hashSecret: string;
  freePerDay: number;
  proPerDay: number;
  proPerMonth: number;
  ipPerDay: number;
  /** `/api/session` calls per address: each one costs Google quota. */
  sessionsPerIpDay: number;
  /** Money is counted in integer micro-USD so counters never drift. */
  spendCapMicroUsd: number;
  /** Where free scans stop, so the rest of the cap is left for Pro. */
  freeSpendCapMicroUsd: number;
  /** USD per 1M tokens, which is the same number as micro-USD per token. */
  priceIn: number;
  priceOut: number;
}

/**
 * Generous bound for one request's input: one image (about 1,100 tokens), the
 * prompt and the response schema are far below this.
 */
export const RESERVE_INPUT_TOKENS = 8_000;
const MIN_SECRET_LENGTH = 16;

type Env = Record<string, string | undefined>;

function parse(env: Env, name: string, fallback: number, pattern: RegExp): number | undefined {
  const raw = env[name];
  if (raw === undefined) return fallback;
  return pattern.test(raw) ? Number(raw) : undefined;
}

const COUNT = /^\d{1,9}$/;
const DECIMAL = /^\d{1,6}(\.\d{1,6})?$/;
/** 0 to 1. */
const SHARE = /^(0(\.\d{1,6})?|1(\.0{1,6})?)$/;

/**
 * undefined = misconfigured. Only an unset limit falls back to its default: a
 * typo must never turn into "no limit". A price of 0 is rejected for the same
 * reason, it would keep the spend cap from ever being reached.
 */
export function readQuotaConfig(env: Env): QuotaConfig | undefined {
  // The Vercel Marketplace integration injects the KV_* names
  // (https://upstash.com/docs/redis/howto/vercelintegration); the UPSTASH_*
  // pair is what a database created on upstash.com shows.
  const storeUrl = env['KV_REST_API_URL'] || env['UPSTASH_REDIS_REST_URL'];
  const storeToken = env['KV_REST_API_TOKEN'] || env['UPSTASH_REDIS_REST_TOKEN'];
  const hashSecret = env['QUOTA_HASH_SECRET'];
  if (!storeUrl?.startsWith('https://') || !storeToken) return undefined;
  if (!hashSecret || hashSecret.length < MIN_SECRET_LENGTH) return undefined;

  const freePerDay = parse(env, 'FREE_SCANS_PER_DAY', 2, COUNT);
  const proPerDay = parse(env, 'PRO_SCANS_PER_DAY', 8, COUNT);
  const proPerMonth = parse(env, 'PRO_SCANS_PER_MONTH', 150, COUNT);
  const ipPerDay = parse(env, 'IP_ATTEMPTS_PER_DAY', 60, COUNT);
  const sessionsPerIpDay = parse(env, 'SESSION_ATTEMPTS_PER_IP_DAY', 60, COUNT);
  const capUsd = parse(env, 'DAILY_SPEND_CAP_USD', 10, DECIMAL);
  const freeShare = parse(env, 'FREE_SPEND_SHARE', 0.7, SHARE);
  const priceIn = parse(env, 'PRICE_IN_PER_MTOK', 2, DECIMAL);
  const priceOut = parse(env, 'PRICE_OUT_PER_MTOK', 12, DECIMAL);
  if (
    freePerDay === undefined ||
    proPerDay === undefined ||
    proPerMonth === undefined ||
    ipPerDay === undefined ||
    sessionsPerIpDay === undefined ||
    capUsd === undefined ||
    freeShare === undefined ||
    !priceIn ||
    !priceOut
  ) {
    return undefined;
  }
  return {
    storeUrl,
    storeToken,
    hashSecret,
    freePerDay,
    proPerDay,
    proPerMonth,
    ipPerDay,
    sessionsPerIpDay,
    spendCapMicroUsd: Math.round(capUsd * 1_000_000),
    freeSpendCapMicroUsd: Math.round(capUsd * 1_000_000 * freeShare),
    priceIn,
    priceOut,
  };
}

/** RevenueCat app user IDs, including `$RCAnonymousID:<32 hex>`. */
const USER_ID = /^[A-Za-z0-9$:._-]{8,100}$/;

export interface Identity {
  userId: string;
  ip: string;
}

/**
 * The user ID is whatever the client says: it only says whom to ask RevenueCat
 * about (entitlement.ts). The IP comes
 * from `x-vercel-forwarded-for`, which Vercel sets itself and a client cannot
 * override (https://vercel.com/docs/headers/request-headers).
 */
export function readIdentity(headers: Headers, ipv6Groups = 4): Identity | undefined {
  const userId = headers.get('x-snapcal-user') ?? '';
  const ip = (headers.get('x-vercel-forwarded-for') ?? '').split(',')[0]!.trim();
  return USER_ID.test(userId) && isIP(ip)
    ? { userId, ip: ipBucket(ip, ipv6Groups) }
    : undefined;
}

/**
 * What the IP limit counts. One IPv6 subscriber usually holds a whole /64, so
 * counting full addresses would hand out unlimited identities. [ipv6Groups] is
 * the prefix length in 16-bit groups: 4 = /64, 3 = /48.
 */
function ipBucket(ip: string, ipv6Groups: number): string {
  if (isIP(ip) === 4) return ip;
  // The URL parser yields one spelling per address: lower case, hex groups,
  // at most one `::`. It does not accept a zone suffix.
  const host = new URL(`http://[${ip.split('%')[0]}]`).hostname.slice(1, -1);
  const [head = [], tail = []] = host.split('::').map((part) => part.split(':').filter(Boolean));
  const zeros = Array<string>(8 - head.length - tail.length).fill('0');
  const groups = [...head, ...zeros, ...tail].map((g) => parseInt(g, 16));
  // IPv4-mapped (::ffff:a.b.c.d) is an IPv4 client, not one shared /64.
  if (groups.slice(0, 5).every((g) => g === 0) && groups[5] === 0xffff) {
    return groups.slice(6).flatMap((g) => [g >> 8, g & 0xff]).join('.');
  }
  const prefix = groups.slice(0, ipv6Groups).map((g) => g.toString(16));
  return `${prefix.join(':')}::/${ipv6Groups * 16}`;
}

/** Keys every stored ID and IP, so the store never holds a raw one. */
export function keyedHash(q: QuotaConfig, kind: 'user' | 'ip', value: string): string {
  return createHmac('sha256', q.hashSecret).update(`${kind}:${value}`).digest('hex');
}

export function reserveCostMicroUsd(q: QuotaConfig): number {
  return Math.ceil(RESERVE_INPUT_TOKENS * q.priceIn + MAX_OUTPUT_TOKENS * q.priceOut);
}

/** undefined when Google did not report enough to know what it will bill. */
export function actualCostMicroUsd(q: QuotaConfig, usage: Usage): number | undefined {
  const { promptTokens, outputTokens, thoughtsTokens = 0 } = usage;
  if (promptTokens === undefined || outputTokens === undefined) return undefined;
  return Math.ceil(promptTokens * q.priceIn + (outputTokens + thoughtsTokens) * q.priceOut);
}

// Redis runs a script as one step, so parallel requests cannot all pass the
// last free slot. Nothing is written unless every limit passes.
// KEYS: user day, user month, IP day, spend day.
// ARGV: day limit, month limit (-1 = none), IP limit, spend cap, reservation,
//       day TTL, month TTL.
export const RESERVE_SCRIPT = `
local function count(k) return tonumber(redis.call('GET', k) or '0') end
local month = tonumber(ARGV[2])
if count(KEYS[1]) >= tonumber(ARGV[1]) then return 'day' end
if month >= 0 and count(KEYS[2]) >= month then return 'month' end
if count(KEYS[3]) >= tonumber(ARGV[3]) then return 'ip' end
if count(KEYS[4]) + tonumber(ARGV[5]) > tonumber(ARGV[4]) then return 'spend' end
redis.call('INCR', KEYS[1])
redis.call('EXPIRE', KEYS[1], ARGV[6])
if month >= 0 then
  redis.call('INCR', KEYS[2])
  redis.call('EXPIRE', KEYS[2], ARGV[7])
end
redis.call('INCR', KEYS[3])
redis.call('EXPIRE', KEYS[3], ARGV[6])
redis.call('INCRBY', KEYS[4], ARGV[5])
redis.call('EXPIRE', KEYS[4], ARGV[6])
return 'ok'
`;

// An expired key is left alone: writing to it would create a key with no TTL.
// The IP attempt is never given back, so failures cannot spend without limit.
// KEYS: user day, user month, spend day.
// ARGV: how many user keys to give back (0-2), spend correction.
export const FINISH_SCRIPT = `
for i = 1, tonumber(ARGV[1]) do
  if tonumber(redis.call('GET', KEYS[i]) or '0') > 0 then redis.call('DECR', KEYS[i]) end
end
if tonumber(ARGV[2]) ~= 0 and redis.call('EXISTS', KEYS[3]) == 1 then
  redis.call('INCRBY', KEYS[3], ARGV[2])
end
return 'ok'
`;

export const DAY_TTL_S = 48 * 3600;
export const MONTH_TTL_S = 35 * 24 * 3600;

export type Limit = 'day' | 'month' | 'ip' | 'spend' | 'store';

export interface Reservation {
  plan: Plan;
  userDayKey: string;
  userMonthKey: string;
  spendKey: string;
  microUsd: number;
}

export type ReserveResult = { ok: true; reservation: Reservation } | { ok: false; limit: Limit };

/** Fails closed: any store problem or unexpected reply means no Gemini call. */
export async function reserve(
  store: Store,
  q: QuotaConfig,
  who: Identity,
  plan: Plan,
  nowMs: number,
): Promise<ReserveResult> {
  const day = new Date(nowMs).toISOString().slice(0, 10); // UTC
  const user = `q:user:${keyedHash(q, 'user', who.userId)}`;
  const userDayKey = `${user}:${day}`;
  const userMonthKey = `${user}:${day.slice(0, 7)}`;
  const spendKey = `q:spend:${day}`;
  const microUsd = reserveCostMicroUsd(q);
  try {
    const reply = await store.eval(
      RESERVE_SCRIPT,
      [userDayKey, userMonthKey, `q:ip:${keyedHash(q, 'ip', who.ip)}:${day}`, spendKey],
      [
        plan === 'pro' ? q.proPerDay : q.freePerDay,
        plan === 'pro' ? q.proPerMonth : -1,
        q.ipPerDay,
        plan === 'pro' ? q.spendCapMicroUsd : q.freeSpendCapMicroUsd,
        microUsd,
        DAY_TTL_S,
        MONTH_TTL_S,
      ],
    );
    if (reply === 'ok') {
      return { ok: true, reservation: { plan, userDayKey, userMonthKey, spendKey, microUsd } };
    }
    if (reply === 'day' || reply === 'month' || reply === 'ip' || reply === 'spend') {
      return { ok: false, limit: reply };
    }
    return { ok: false, limit: 'store' };
  } catch {
    return { ok: false, limit: 'store' };
  }
}

/**
 * Call exactly once per reservation. Gives the user's scan back when they got
 * no estimate, and replaces the reserved cost with the real one: zero when
 * Google does not bill the call, else from the usage it reported. Without
 * either it may still bill, so the reservation stays.
 * Best effort and never throws: returns false if the store could not be told.
 */
export async function finish(
  store: Store,
  q: QuotaConfig,
  r: Reservation,
  delivered: boolean,
  usage: Usage,
  billed?: false,
): Promise<boolean> {
  const refund = delivered ? 0 : r.plan === 'pro' ? 2 : 1;
  const actual = billed === false ? 0 : actualCostMicroUsd(q, usage);
  const delta = actual === undefined ? 0 : actual - r.microUsd;
  if (refund === 0 && delta === 0) return true;
  try {
    await store.eval(FINISH_SCRIPT, [r.userDayKey, r.userMonthKey, r.spendKey], [refund, delta]);
    return true;
  } catch {
    return false;
  }
}

// KEYS: session calls of this IP today. ARGV: limit, TTL.
export const SESSION_SCRIPT = `
if tonumber(redis.call('GET', KEYS[1]) or '0') >= tonumber(ARGV[1]) then return 'ip' end
redis.call('INCR', KEYS[1])
redis.call('EXPIRE', KEYS[1], ARGV[2])
return 'ok'
`;

/** Fails closed like `reserve`. Never given back: the point is to bound tries. */
export async function reserveSession(
  store: Store,
  q: QuotaConfig,
  ip: string,
  nowMs: number,
): Promise<'ok' | 'ip' | 'store'> {
  const day = new Date(nowMs).toISOString().slice(0, 10); // UTC
  try {
    const reply = await store.eval(
      SESSION_SCRIPT,
      [`q:session:${keyedHash(q, 'ip', ip)}:${day}`],
      [q.sessionsPerIpDay, DAY_TTL_S],
    );
    return reply === 'ok' || reply === 'ip' ? reply : 'store';
  } catch {
    return 'store';
  }
}
