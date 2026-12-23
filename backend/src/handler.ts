import { createHash, timingSafeEqual } from 'node:crypto';
import { BodyTooLargeError, isJpeg, readCappedBody } from './body.js';
import { readConfig, type Config, type Env } from './config.js';
import { errorResponse, jsonResponse, type ErrorCode } from './errors.js';
import { callGemini, type Usage } from './gemini.js';
import { logEvent, type Logger } from './log.js';
import { parseLocale } from './prompt.js';
import { validateModelOutput } from './validate.js';

export type AuthResult =
  | { ok: true; subject?: string }
  | { ok: false; code: 'unauthorized' | 'quota_exceeded' | 'bad_request' };

/** Phase 3 seam: entitlement, Play Integrity and quotas replace the dev token here. */
export type Authorize = (request: Request, cfg: Config) => Promise<AuthResult>;

export interface Deps {
  fetch: typeof fetch;
  env: Env;
  log: Logger;
  now: () => number;
  authorize: Authorize;
}

function digest(s: string): Buffer {
  return createHash('sha256').update(s).digest();
}

/** Hash both sides so timingSafeEqual never sees a length mismatch. */
export const devTokenAuthorize: Authorize = async (request, cfg) => {
  const given = request.headers.get('x-snapcal-dev-token') ?? '';
  return timingSafeEqual(digest(given), digest(cfg.devToken))
    ? { ok: true }
    : { ok: false, code: 'unauthorized' };
};

export function defaultDeps(): Deps {
  return {
    fetch: globalThis.fetch,
    env: process.env,
    log: logEvent,
    now: () => Date.now(),
    authorize: devTokenAuthorize,
  };
}

export function createEstimateHandler(deps: Deps): (request: Request) => Promise<Response> {
  return async (request) => {
    const started = deps.now();
    let bytes = 0;
    let model: string | undefined;
    let usage: Usage = {};
    const fail = (code: ErrorCode): Response => {
      deps.log({ outcome: 'error', code, ms: deps.now() - started, bytes, model, ...usage });
      return errorResponse(code);
    };

    try {
      const cfgResult = readConfig(deps.env);
      if (!cfgResult.ok) return fail(cfgResult.code);
      const cfg = cfgResult.config;
      model = cfg.model;

      const auth = await deps.authorize(request, cfg);
      if (!auth.ok) return fail(auth.code);
      // After auth so an unauthenticated caller cannot learn whether the proxy is on.
      if (!cfg.enabled) return fail('disabled');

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
      const result = await callGemini({ fetch: deps.fetch }, cfg, image, locale);
      usage = result.usage;
      if (!result.ok) return fail(result.code);

      const wire = validateModelOutput(result.json);
      if ('code' in wire) return fail(wire.code);

      deps.log({
        outcome: wire.status === 'ok' ? 'ok' : 'not_food',
        ms: deps.now() - started,
        bytes,
        model,
        ...usage,
      });
      return jsonResponse(wire);
    } catch {
      // Never log the caught error: its message may carry request data.
      return fail('upstream_error');
    }
  };
}
