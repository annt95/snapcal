# snapcal-proxy

Vercel Function `POST /api/estimate`: receives a meal photo (raw JPEG), asks
Gemini for an estimate with structured output, validates the answer and returns
the wire format in `contract/estimate/README.md`. Plain `fetch`, no runtime
dependencies (dev only: `typescript`, `@types/node`).

## Environment variables (set on Vercel, never in the repo)

| Name | Value |
|---|---|
| `GEMINI_API_KEY` | Your Gemini key. Mark it **Sensitive**. Only sent in the `x-goog-api-key` header. |
| `GEMINI_MODEL` | Model ID, e.g. `gemini-3.1-pro-preview`. No default in code; check the ID in Google's docs (preview IDs get renamed). |
| `ESTIMATE_ENABLED` | `1` to switch on. Anything else answers 503 `disabled`, so a fresh deploy costs nothing. |
| `PROXY_DEV_TOKEN` | Any long random string. Missing = 500 `misconfigured`. |
| `GEMINI_TIMEOUT_MS` | Optional, default `30000`, clamped to 1000..55000 so it always ends before `maxDuration` (60 s in `vercel.json`). |

### About `PROXY_DEV_TOKEN`

The app sends it as `X-SnapCal-Dev-Token`. It ships inside An's debug APK, so
it only guards against a leaked URL, not against a determined attacker who
unpacks the APK. Phase 3 replaces it with RevenueCat entitlement, Play
Integrity and quotas. Until then the endpoint can spend your Gemini money:
set a Google Cloud billing budget alert and keep the URL out of public builds.

## Checks

`npm run lint` is a TypeScript type check (`tsc --noEmit`); there is no ESLint.
`npm test` compiles and runs the Node test runner.

## Cost note

Thinking tokens are billed as output tokens. The structured log line carries
the token counts per scan, so read the real cost per scan from there.

## Deploy (An)

1. Vercel: import the repo as project `snapcal-proxy`, **Root Directory**
   `backend`, region `sin1` (also set in `vercel.json`).
2. Add the env vars above (Production). Redeploy after changing them.
3. Try it (placeholders only):

```
curl -X POST "https://<your-proxy-domain>/api/estimate?locale=en" \
  -H "Content-Type: image/jpeg" \
  -H "X-SnapCal-Dev-Token: <PROXY_DEV_TOKEN>" \
  --data-binary @meal.jpg
```

Use the production domain: Preview deployments are protected and answer 401.
Vercel Hobby is non-commercial; a paid app needs Pro.

## Rules

- Never store or log the image, base64, headers, query, IP, item names or the
  model text. `src/log.ts` has the only log line (outcome, code, size,
  timings, token counts). A caught error's message or stack is never logged.
- `locale` is whitelisted (`en vi id es pt`, else `en`) before it reaches the
  prompt. The prompt tells the model to treat text in the photo as data.
- Vercel's own platform logs still record IP, path and query.

## Develop

```
npm ci
npm run lint
npm test      # compiles to .test-dist/, runs node --test; reads ../contract/estimate/
```
