import { BodyTooLargeError, readCappedBody } from './body.js';
import type { Env } from './config.js';
import { errorResponse, jsonResponse, type ErrorCode } from './errors.js';
import {
  createIntegrityDecoder,
  judge,
  readServiceAccount,
  type GoogleFailure,
} from './integrity.js';
import { logEvent, type LogEvent, type Logger } from './log.js';
import { readIdentity, readQuotaConfig, reserveSession } from './quota.js';
import { issueSession, MIN_TOKEN_SECRET_LENGTH, SESSION_TTL_S } from './session.js';
import { createUpstashStore, type Store } from './store.js';

/** Integrity tokens are a few KB; this is far above that. */
export const MAX_SESSION_BODY_BYTES = 16 * 1024;

export interface SessionDeps {
  fetch: typeof fetch;
  env: Env;
  log: Logger;
  now: () => number;
  /** Tests only; production builds the Upstash store from env and `fetch`. */
  store?: Store;
}

export function defaultSessionDeps(): SessionDeps {
  return {
    fetch: globalThis.fetch,
    env: process.env,
    log: logEvent,
    now: () => Date.now(),
  };
}

const CODE_FOR: Record<GoogleFailure, ErrorCode> = {
  rejected: 'integrity_refused',
  auth: 'misconfigured',
  // Google's daily quota is used up: fail closed until it resets.
  quota: 'upstream_busy',
  http: 'upstream_error',
  timeout: 'upstream_timeout',
  malformed: 'upstream_error',
};

function readIntegrityToken(body: Uint8Array): string | undefined {
  try {
    const value = (JSON.parse(new TextDecoder().decode(body)) as { integrityToken?: unknown })
      ?.integrityToken;
    return typeof value === 'string' && value ? value : undefined;
  } catch {
    return undefined;
  }
}

/** `POST /api/session`: a Play Integrity token in, a session token out. */
export function createSessionHandler(deps: SessionDeps): (request: Request) => Promise<Response> {
  const decode = createIntegrityDecoder();

  return async (request) => {
    const started = deps.now();
    let bytes = 0;
    const done = (outcome: LogEvent['outcome'], extra: Partial<LogEvent> = {}): void => {
      deps.log({ route: 'session', outcome, ms: deps.now() - started, bytes, ...extra });
    };
    const fail = (code: ErrorCode, extra: Partial<LogEvent> = {}): Response => {
      done('error', { code, ...extra });
      return errorResponse(code);
    };

    try {
      const quota = readQuotaConfig(deps.env);
      const secret = deps.env['PROXY_TOKEN_SECRET'] ?? '';
      const account = readServiceAccount(deps.env['GOOGLE_SERVICE_ACCOUNT_JSON']);
      if (!quota || secret.length < MIN_TOKEN_SECRET_LENGTH || !account) {
        return fail('misconfigured');
      }
      // Off switch first: nothing is spent while scans are off.
      if (deps.env['ESTIMATE_ENABLED'] !== '1') return fail('disabled');

      // Wider than the scan limit's /64: each try here costs Google quota, and
      // a /48 is cheap to get.
      const who = readIdentity(request.headers, 3);
      if (!who) return fail('bad_request');
      const type = (request.headers.get('content-type') ?? '').split(';')[0]?.trim().toLowerCase();
      if (type !== 'application/json') return fail('unsupported_media_type');
      let body: Uint8Array;
      try {
        body = await readCappedBody(request, MAX_SESSION_BODY_BYTES);
      } catch (e) {
        return fail(e instanceof BodyTooLargeError ? 'payload_too_large' : 'bad_request');
      }
      bytes = body.byteLength;
      const integrityToken = readIntegrityToken(body);
      if (!integrityToken) return fail('bad_request');

      // Every decode costs Google quota, so the address is counted before it.
      const store = deps.store ?? createUpstashStore(deps.fetch, quota.storeUrl, quota.storeToken);
      const slot = await reserveSession(store, quota, who.ip, deps.now());
      if (slot === 'store') return fail('disabled', { limit: slot });
      if (slot === 'ip') return fail('quota_exceeded', { limit: slot });

      const decoded = await decode(deps, account, integrityToken);
      if (!decoded.ok) return fail(CODE_FOR[decoded.failure], { google: decoded.failure });
      const refusal = judge(decoded.payload, who.userId, deps.now());
      if (refusal) return fail('integrity_refused', { refusal });

      done('ok');
      return jsonResponse({
        token: issueSession(secret, who.userId, deps.now()),
        expiresIn: SESSION_TTL_S,
      });
    } catch {
      // Never log the caught error: its message may carry request data.
      return fail('upstream_error');
    }
  };
}
