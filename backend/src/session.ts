import { createHash, createHmac, timingSafeEqual } from 'node:crypto';

/** Short on purpose: the Play Integrity verdict behind it is not re-checked until it expires. */
export const SESSION_TTL_S = 3600;
export const MIN_TOKEN_SECRET_LENGTH = 32;

export function digest(s: string): Buffer {
  return createHash('sha256').update(s).digest();
}

function hmac(secret: string, value: string): string {
  return createHmac('sha256', secret).update(value).digest('base64url');
}

/**
 * `v1.<expiry, unix seconds>.<hashed user ID>.<HMAC of the three>`. The user ID
 * is only in there as a keyed hash, so a token is useless with any other ID.
 */
function build(secret: string, userId: string, exp: number): string {
  const body = `v1.${exp}.${hmac(secret, `user:${userId}`)}`;
  return `${body}.${hmac(secret, body)}`;
}

export function issueSession(secret: string, userId: string, nowMs: number): string {
  return build(secret, userId, Math.floor(nowMs / 1000) + SESSION_TTL_S);
}

export function verifySession(
  secret: string,
  token: string,
  userId: string,
  nowMs: number,
): boolean {
  const exp = /^v1\.(\d{1,12})\./.exec(token)?.[1];
  if (exp === undefined) return false;
  // Rebuilt and compared as a whole, over digests so the length cannot throw.
  const same = timingSafeEqual(digest(token), digest(build(secret, userId, Number(exp))));
  return same && Number(exp) * 1000 > nowMs;
}
