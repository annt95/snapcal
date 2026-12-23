# snapcal-proxy

Vercel Function `POST /api/estimate`: receives a meal photo (raw JPEG), asks
Gemini for an estimate with structured output, validates the answer and returns
the wire format in `contract/estimate/README.md`. Scan limits and a daily spend
cap are enforced with counters in Upstash Redis. Plain `fetch`, no runtime
dependencies (dev only: `typescript`, `@types/node`).

## Environment variables (set on Vercel, never in the repo)

| Name | Value |
|---|---|
| `GEMINI_API_KEY` | Your Gemini key. Mark it **Sensitive**. Only sent in the `x-goog-api-key` header. |
| `GEMINI_MODEL` | Model ID, e.g. `gemini-3.1-pro-preview`. No default in code; check the ID in Google's docs (preview IDs get renamed). |
| `ESTIMATE_ENABLED` | `1` to switch on. Anything else answers 503 `disabled`, so a fresh deploy costs nothing. |
| `PROXY_DEV_TOKEN` | Any long random string. Missing = 500 `misconfigured`. |
| `GEMINI_TIMEOUT_MS` | Optional, default `30000`, clamped to 1000..50000 so Gemini plus the two store calls end before `maxDuration` (60 s in `vercel.json`). |
| `KV_REST_API_URL` | Required. Added by the Upstash integration (step 2 below). Must be `https`. `UPSTASH_REDIS_REST_URL` is read if it is absent. |
| `KV_REST_API_TOKEN` | Required. Same source; the read-only token does not work. `UPSTASH_REDIS_REST_TOKEN` is read if it is absent. |
| `QUOTA_HASH_SECRET` | Required, at least 16 characters (use `openssl rand -hex 32`). Mark it **Sensitive**. Keys the hashes of user ID and IP; changing it resets every user and IP counter. |
| `FREE_SCANS_PER_DAY` | Optional, default `2`. |
| `PRO_SCANS_PER_DAY` | Optional, default `8`. |
| `PRO_SCANS_PER_MONTH` | Optional, default `150`. |
| `IP_ATTEMPTS_PER_DAY` | Optional, default `60`. |
| `DAILY_SPEND_CAP_USD` | Optional, default `10`. `0` stops all scans. |
| `PRICE_IN_PER_MTOK` | Optional, default `2` (USD per 1M input tokens). Must be above 0. |
| `PRICE_OUT_PER_MTOK` | Optional, default `12` (USD per 1M output tokens, thinking included). Must be above 0. |

Limits are whole numbers, money values plain decimals. A variable that is set but
empty or unreadable makes every request answer 500 `misconfigured`.

### About `PROXY_DEV_TOKEN`

The app sends it as `X-SnapCal-Dev-Token`. It ships inside An's debug APK, so
it only guards against a leaked URL, not against a determined attacker who
unpacks the APK. RevenueCat entitlement and Play Integrity replace it later.
Until then the quotas limit what the endpoint can spend, but keep the Google
Cloud billing budget alert and keep the URL out of public builds.

## Limits

One Lua script checks every limit and reserves in a single step, so parallel
requests cannot all take the last slot. Days and months are **UTC**.

| Counter | Limit | Answer when full | Kept for |
|---|---|---|---|
| user, per day | free 2, Pro 8 | 429 `quota_exceeded` | 48 h after the last scan |
| user, per month (Pro only) | 150 | 429 `quota_exceeded` | 35 days after the last scan |
| IP (IPv6: its /64), per day | 60 attempts | 429 `quota_exceeded` | 48 h |
| whole proxy, spend per day | 10 USD | 503 `disabled` | 48 h |

The IP limit is loose on purpose: mobile carriers and offices put many people
behind one address, and 60 covers 30 free users using both scans. It still
bounds one address to about 3.90 USD a day in the worst case.

Requests refused for auth, the off switch, headers, type, size or JPEG check do
not count. A refused limit writes nothing.

| After reserving | User's scan | IP attempt | Spend |
|---|---|---|---|
| Estimate returned | counted | counted | actual cost |
| `not_food`, unrecognised, bad output, with token usage | given back | counted | actual cost |
| Gemini answered 4xx or 5xx | given back | counted | 0 ([not billed](https://ai.google.dev/gemini-api/docs/billing)) |
| Timeout, network error, 200 without token usage | given back | counted | reservation kept (Google may bill it) |

### Cost arithmetic

Money is counted in micro-USD, and USD per 1M tokens is micro-USD per token.

- Reserved before each call: 8,000 input tokens x 2 + 4,096 output tokens
  (`maxOutputTokens`, assumed to include thinking) x 12 = 16,000 + 49,152 =
  **65,152 micro-USD (0.065 USD)**.
- Settled afterwards: `promptTokens` x 2 + (`outputTokens` + `thoughtsTokens`) x 12.
  For example 1,200 / 300 / 50 is 6,600 micro-USD.
- With a 10 USD cap at most 153 calls can be in flight at once, and new scans
  stop once less than 0.065 USD is left.

These prices are not verified. Read real token counts from the logs. At the
estimated 0.01-0.03 USD per scan a yearly subscriber (about 0.71 USD net a
month) who scans more than about once a day costs more than they pay.

### Failure behaviour

- Store unset: 500 `misconfigured`. Store unreachable, slow (2 s) or answering
  oddly: 503 `disabled`, and Gemini is not called. The log line says
  `limit: "store"` (the spend cap says `limit: "spend"`).
- If the store applies a reservation but the reply is lost, that scan and its
  reserved cost stay counted.
- The refund / settle call is tried once. If it fails the estimate is still
  returned, the log line has `settleFailed: true`, and the counters stay high
  until they expire. The same happens if the function is killed mid-request.

### Known limitations

- `X-SnapCal-User` is whatever the client sends until the RevenueCat check
  lands. Someone with the dev token can invent IDs and get a fresh quota each
  time; only the IP limit and the spend cap stop them.
- Everyone is on the free plan: the server has no way to verify Pro yet and
  never trusts a client that claims it.
- An IPv6 client holding more than one /64 (a /56 or /48) can rotate them and
  get past the IP limit. The spend cap still holds.
- One person can use up the daily cap for everyone if they rotate both.

## Checks

`npm run lint` is a TypeScript type check (`tsc --noEmit`); there is no ESLint.
`npm test` compiles and runs the Node test runner.

## Cost note

Thinking tokens are billed as output tokens. The structured log line carries
the token counts per scan, so read the real cost per scan from there (see
Cost arithmetic above).

## Deploy (An)

1. Vercel: import the repo as project `snapcal-proxy`, **Root Directory**
   `backend`, region `sin1` (also set in `vercel.json`).
2. In the Vercel project: Storage (Marketplace) > **Upstash** > Redis. Create a
   database near `sin1` (Singapore) and connect it to `snapcal-proxy` for
   Production. It adds `KV_REST_API_URL` and `KV_REST_API_TOKEN` (names from
   <https://upstash.com/docs/redis/howto/vercelintegration>; the EVAL request
   format follows <https://upstash.com/docs/redis/features/restapi>). Leave the
   default prefix, and leave eviction off so counters are not dropped early.
   Check the plan's command limit: a scan uses one script call to reserve and
   usually one to settle, each running several commands.
   Upstash bills each command inside a script (about 13 per free scan, 16 per
   Pro), so the free 500K commands a month are about 38K scans. Running out
   fails closed (503 `disabled`): switch to pay-as-you-go before launch.
3. Add `QUOTA_HASH_SECRET` and the other env vars above (Production). Redeploy
   after changing them.
4. Try it (placeholders only):

```
curl -X POST "https://<your-proxy-domain>/api/estimate?locale=en" \
  -H "Content-Type: image/jpeg" \
  -H "X-SnapCal-Dev-Token: <PROXY_DEV_TOKEN>" \
  -H "X-SnapCal-User: curl-test-user" \
  --data-binary @meal.jpg
```

Use the production domain: Preview deployments are protected and answer 401.
Vercel Hobby is non-commercial; a paid app needs Pro.

## Rules

- Never store or log the image, base64, headers, query, IP, user ID, item names
  or the model text. The store gets only HMAC-SHA256 hashes of user ID and IP.
  Never log the store URL, token or keys. `src/log.ts` has the only log line (outcome, code, size,
  timings, token counts, which limit refused, failed settle). A caught error's message or stack is never logged.
- `locale` is whitelisted (`en vi id es pt`, else `en`) before it reaches the
  prompt. The prompt tells the model to treat text in the photo as data.
- Vercel's own platform logs still record IP, path and query.

## Develop

```
npm ci
npm run lint
npm test      # compiles to .test-dist/, runs node --test; reads ../contract/estimate/
```
