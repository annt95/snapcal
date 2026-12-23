import { timingSafeEqual } from 'node:crypto';
import { BodyTooLargeError, isJpeg, readCappedBody } from './body.js';
import { readConfig, type Config, type Env } from './config.js';
import { resolvePlan } from './entitlement.js';
import { errorResponse, jsonResponse, type ErrorCode } from './errors.js';
import { callGemini, type Usage } from './gemini.js';
import { logEvent, type LogEvent, type Logger } from './log.js';
import { parseLocale, type Locale } from './prompt.js';
import { finish, readIdentity, reserve, type Plan } from './quota.js';
import { digest, verifySession } from './session.js';
import { createUpstashStore, type Store } from './store.js';
import { validateModelOutput, type Wire } from './validate.js';

export type AuthResult =
  // `plan` is only ever set from a server-side check, never from a client claim.
  | { ok: true; plan?: Plan }
  | { ok: false; code: 'unauthorized' | 'quota_exceeded' | 'bad_request' };

/**
 * Entitlement is not checked here but after the body checks, so junk requests
 * cost no lookup.
 */
export type Authorize = (request: Request, cfg: Config, nowMs: number) => Promise<AuthResult>;

export interface Deps {
  fetch: typeof fetch;
  env: Env;
  log: Logger;
  now: () => number;
  authorize: Authorize;
  /** Tests only; production builds the Upstash store from env and `fetch`. */
  store?: Store;
}

/**
 * A session token from `/api/session` for this user ID, or, only when the
 * config allows it, the dev token.
 */
export const authorize: Authorize = async (request, cfg, nowMs) => {
  const session = request.headers.get('x-snapcal-session');
  const user = request.headers.get('x-snapcal-user') ?? '';
  if (session && cfg.tokenSecret && verifySession(cfg.tokenSecret, session, user, nowMs)) {
    return { ok: true };
  }
  const given = request.headers.get('x-snapcal-dev-token') ?? '';
  // Hash both sides so timingSafeEqual never sees a length mismatch.
  return cfg.devToken && timingSafeEqual(digest(given), digest(cfg.devToken))
    ? { ok: true }
    : { ok: false, code: 'unauthorized' };
};

export function defaultDeps(): Deps {
  return {
    fetch: globalThis.fetch,
    env: process.env,
    log: logEvent,
    now: () => Date.now(),
    authorize,
  };
}

type Outcome = { usage: Usage; billed?: false } & ({ wire: Wire } | { code: ErrorCode });

/** Never throws, so the caller always reaches its refund / settle step. */
async function estimate(
  deps: Deps,
  cfg: Config,
  image: Uint8Array,
  locale: Locale,
): Promise<Outcome> {
  let usage: Usage = {};
  try {
    const result = await callGemini({ fetch: deps.fetch }, cfg, image, locale);
    usage = result.usage;
    if (!result.ok) return { usage, billed: result.billed, code: result.code };
    const wire = validateModelOutput(result.json);
    return 'code' in wire ? { usage, code: wire.code } : { usage, wire };
  } catch {
    return { usage, code: 'upstream_error' };
  }
}

export function createEstimateHandler(deps: Deps): (request: Request) => Promise<Response> {
  return async (request) => {
    const started = deps.now();
    let bytes = 0;
    let model: string | undefined;
    let usage: Usage = {};
    let seen: Pick<LogEvent, 'plan' | 'entitlement' | 'stalePro'> = {};
    const fail = (code: ErrorCode, extra: Partial<LogEvent> = {}): Response => {
      deps.log({ outcome: 'error', code, ms: deps.now() - started, bytes, model, ...usage, ...seen, ...extra });
      return errorResponse(code);
    };

    try {
      const cfgResult = readConfig(deps.env);
      if (!cfgResult.ok) return fail(cfgResult.code);
      const cfg = cfgResult.config;
      model = cfg.model;

      const auth = await deps.authorize(request, cfg, deps.now());
      if (!auth.ok) return fail(auth.code);
      // After auth so an unauthenticated caller cannot learn whether the proxy is on.
      if (!cfg.enabled) return fail('disabled');

      const who = readIdentity(request.headers);
      if (!who) return fail('bad_request');

      const type = (request.headers.get('content-type') ?? '').split(';')[0]?.trim().toLowerCase();
      if (type !== 'image/jpeg') return fail('unsupported_media_type');

      let image: Uint8Array;
      try {
        image = await readCappedBody(request);
      } catch (e) {
        return fail(e instanceof BodyTooLargeError ? 'payload_too_large' : 'bad_request');
      }
      bytes = image.byteLength;
      if (bytes === 0) return fail('bad_request');
      if (!isJpeg(image)) return fail('unsupported_media_type');

      const locale = parseLocale(new URL(request.url).searchParams.get('locale'));
      // Reserved only now, after every check, so junk does not use up a scan.
      const q = cfg.quota;
      const store = deps.store ?? createUpstashStore(deps.fetch, q.storeUrl, q.storeToken);
      const answer = auth.plan
        ? { plan: auth.plan }
        : await resolvePlan({ fetch: deps.fetch, store, now: deps.now }, cfg.revenueCat, q, who);
      seen = {
        ...(answer.plan === 'pro' && { plan: answer.plan }),
        ...('flag' in answer && { entitlement: answer.flag }),
        ...('stalePro' in answer && { stalePro: answer.stalePro }),
      };
      const slot = await reserve(store, q, who, answer.plan, deps.now());
      if (!slot.ok) {
        const overBudget = slot.limit === 'spend' || slot.limit === 'store';
        return fail(overBudget ? 'disabled' : 'quota_exceeded', { limit: slot.limit });
      }

      const out = await estimate(deps, cfg, image, locale);
      usage = out.usage;
      const delivered = 'wire' in out && out.wire.status === 'ok';
      const settled = await finish(store, q, slot.reservation, delivered, usage, out.billed);
      const extra: Partial<LogEvent> = settled ? {} : { settleFailed: true };
      if ('code' in out) return fail(out.code, extra);

      deps.log({
        outcome: out.wire.status === 'ok' ? 'ok' : 'not_food',
        ms: deps.now() - started,
        bytes,
        model,
        ...usage,
        ...seen,
        ...extra,
      });
      return jsonResponse(out.wire);
    } catch {
      // Never log the caught error: its message may carry request data.
      return fail('upstream_error');
    }
  };
}
