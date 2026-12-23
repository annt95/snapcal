import { createHash, createPrivateKey, sign, type KeyObject } from 'node:crypto';

/** The only app whose verdicts are accepted. Also in `android/app/build.gradle.kts`. */
export const PACKAGE_NAME = 'com.snapcallabs.snapcal';

export const OAUTH_TIMEOUT_MS = 4_000;
export const DECODE_TIMEOUT_MS = 5_000;
/** How old `timestampMillis` may be, and how far ahead of our clock. */
export const MAX_TOKEN_AGE_MS = 5 * 60_000;
export const MAX_CLOCK_SKEW_MS = 60_000;

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPE = 'https://www.googleapis.com/auth/playintegrity';
// https://developer.android.com/google/play/integrity/standard#decrypt-verify
const DECODE_URL = `https://playintegrity.googleapis.com/v1/${PACKAGE_NAME}:decodeIntegrityToken`;

export interface ServiceAccount {
  email: string;
  key: KeyObject;
}

/** The JSON key file of a service account; undefined = missing or unusable. */
export function readServiceAccount(json: string | undefined): ServiceAccount | undefined {
  try {
    const { client_email: email, private_key: pem } = JSON.parse(json ?? '') as Record<
      string,
      unknown
    >;
    if (typeof email !== 'string' || !email || typeof pem !== 'string') return undefined;
    const key = createPrivateKey(pem);
    return key.asymmetricKeyType === 'rsa' ? { email, key } : undefined;
  } catch {
    // Never keep the error: a JSON error quotes the credential.
    return undefined;
  }
}

/** Why Google gave no verdict. A fixed list: it goes to the log. */
export type GoogleFailure =
  | 'rejected'
  | 'auth'
  | 'quota'
  | 'http'
  | 'timeout'
  | 'malformed';

export type Decoded = { ok: true; payload: unknown } | { ok: false; failure: GoogleFailure };

async function call(
  fetchImpl: typeof fetch,
  url: string,
  init: RequestInit,
  timeoutMs: number,
): Promise<{ status: number; body?: unknown } | 'timeout' | 'http' | 'malformed'> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetchImpl(url, { ...init, redirect: 'error', signal: controller.signal });
    if (res.status !== 200) return { status: res.status };
    return { status: 200, body: await res.json() };
  } catch (e) {
    if (controller.signal.aborted) return 'timeout';
    // Never keep `e`: a JSON error quotes the response body.
    return e instanceof SyntaxError ? 'malformed' : 'http';
  } finally {
    clearTimeout(timer);
  }
}

const b64 = (v: object): string => Buffer.from(JSON.stringify(v)).toString('base64url');

// https://developers.google.com/identity/protocols/oauth2/service-account
function assertion(account: ServiceAccount, nowMs: number): string {
  const iat = Math.floor(nowMs / 1000);
  const body = `${b64({ alg: 'RS256', typ: 'JWT' })}.${b64({
    iss: account.email,
    scope: SCOPE,
    aud: TOKEN_URL,
    iat,
    exp: iat + 3600,
  })}`;
  return `${body}.${sign('sha256', Buffer.from(body), account.key).toString('base64url')}`;
}

/**
 * Asks Google to decode integrity tokens. One per warm function: the access
 * token is kept in memory until a minute before it expires.
 */
export function createIntegrityDecoder(): (
  deps: { fetch: typeof fetch; now: () => number },
  account: ServiceAccount,
  integrityToken: string,
) => Promise<Decoded> {
  let cached: { email: string; token: string; until: number } | undefined;

  return async (deps, account, integrityToken) => {
    if (cached?.email !== account.email || cached.until <= deps.now()) {
      const res = await call(
        deps.fetch,
        TOKEN_URL,
        {
          method: 'POST',
          headers: { 'content-type': 'application/x-www-form-urlencoded' },
          body: new URLSearchParams({
            grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
            assertion: assertion(account, deps.now()),
          }).toString(),
        },
        OAUTH_TIMEOUT_MS,
      );
      if (typeof res === 'string') return { ok: false, failure: res };
      if (res.status !== 200) {
        const ours = res.status >= 400 && res.status < 500 && res.status !== 429;
        return { ok: false, failure: ours ? 'auth' : 'http' };
      }
      const { access_token: token, expires_in: ttl } = (res.body ?? {}) as Record<string, unknown>;
      if (typeof token !== 'string' || typeof ttl !== 'number') {
        return { ok: false, failure: 'malformed' };
      }
      cached = { email: account.email, token, until: deps.now() + (ttl - 60) * 1000 };
    }

    const res = await call(
      deps.fetch,
      DECODE_URL,
      {
        method: 'POST',
        headers: { authorization: `Bearer ${cached.token}`, 'content-type': 'application/json' },
        body: JSON.stringify({ integrity_token: integrityToken }),
      },
      DECODE_TIMEOUT_MS,
    );
    if (typeof res === 'string') return { ok: false, failure: res };
    if (res.status === 400) return { ok: false, failure: 'rejected' };
    if (res.status === 401 || res.status === 403) {
      cached = undefined;
      return { ok: false, failure: 'auth' };
    }
    if (res.status === 429) return { ok: false, failure: 'quota' };
    if (res.status !== 200) return { ok: false, failure: 'http' };
    const payload = (res.body as { tokenPayloadExternal?: unknown } | null)?.tokenPayloadExternal;
    return payload ? { ok: true, payload } : { ok: false, failure: 'malformed' };
  };
}

/** The app computes the same in `PlayIntegrity.kt`: keep the two in step. */
export function requestHashFor(userId: string): string {
  return createHash('sha256').update(`snapcal-session-v1\n${userId}`).digest('base64url');
}

export type Refusal = 'package' | 'hash' | 'stale' | 'app' | 'license' | 'device';

/**
 * THE accept policy, and the only place for it. Field meanings:
 * https://developer.android.com/google/play/integrity/verdicts
 *
 * Conservative: the request must be ours, for this user and fresh, and the app
 * must be the Play build (`PLAY_RECOGNIZED`), installed for this account
 * through Play (`LICENSED`), on a certified device
 * (`MEETS_DEVICE_INTEGRITY`). So photo scans do not work on sideloaded copies,
 * devices without Play or a signed-in account, rooted or uncertified devices
 * and ordinary emulators. The rest of the app is unaffected.
 *
 * Replays: Google only says it stops a token "from being reused many times" and
 * then clears the verdicts, which fails the checks below
 * (https://developer.android.com/google/play/integrity/standard#replay-protection).
 * It does not promise single use. We keep no list of our own because the most a
 * replay can get is a session for the same user ID (`requestHash`) while the
 * token is within [MAX_TOKEN_AGE_MS], and each try counts against the IP limit.
 */
export function judge(payload: unknown, userId: string, nowMs: number): Refusal | undefined {
  const p = (payload ?? {}) as {
    requestDetails?: {
      requestPackageName?: unknown;
      requestHash?: unknown;
      timestampMillis?: unknown;
    };
    appIntegrity?: { appRecognitionVerdict?: unknown; packageName?: unknown };
    accountDetails?: { appLicensingVerdict?: unknown };
    deviceIntegrity?: { deviceRecognitionVerdict?: unknown };
  };
  const request = p.requestDetails;
  if (request?.requestPackageName !== PACKAGE_NAME) return 'package';
  if (request.requestHash !== requestHashFor(userId)) return 'hash';
  const at = Number(request.timestampMillis);
  if (!(nowMs - at <= MAX_TOKEN_AGE_MS && at - nowMs <= MAX_CLOCK_SKEW_MS)) return 'stale';
  if (
    p.appIntegrity?.appRecognitionVerdict !== 'PLAY_RECOGNIZED' ||
    p.appIntegrity.packageName !== PACKAGE_NAME
  ) {
    return 'app';
  }
  if (p.accountDetails?.appLicensingVerdict !== 'LICENSED') return 'license';
  const device = p.deviceIntegrity?.deviceRecognitionVerdict;
  if (!Array.isArray(device) || !device.includes('MEETS_DEVICE_INTEGRITY')) return 'device';
  return undefined;
}
