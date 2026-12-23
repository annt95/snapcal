export type ErrorCode =
  | 'bad_request'
  | 'unauthorized'
  | 'payload_too_large'
  | 'unsupported_media_type'
  | 'unrecognised'
  | 'quota_exceeded'
  | 'integrity_refused'
  | 'misconfigured'
  | 'upstream_error'
  | 'bad_model_output'
  | 'disabled'
  | 'upstream_busy'
  | 'upstream_timeout';

// Mirrors the table in contract/estimate/README.md.
export const STATUS: Record<ErrorCode, number> = {
  bad_request: 400,
  unauthorized: 401,
  integrity_refused: 403,
  payload_too_large: 413,
  unsupported_media_type: 415,
  unrecognised: 422,
  quota_exceeded: 429,
  misconfigured: 500,
  upstream_error: 502,
  bad_model_output: 502,
  disabled: 503,
  upstream_busy: 503,
  upstream_timeout: 504,
};

const HEADERS = {
  'content-type': 'application/json',
  'cache-control': 'no-store',
};

export function errorResponse(code: ErrorCode): Response {
  return new Response(JSON.stringify({ error: { code } }), {
    status: STATUS[code],
    headers: HEADERS,
  });
}

export function jsonResponse(body: unknown): Response {
  return new Response(JSON.stringify(body), { status: 200, headers: HEADERS });
}
