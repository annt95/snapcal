# Estimate wire contract (app <-> proxy)

The format of `POST /api/estimate`. The Flutter parser
(`lib/features/estimate/domain/estimate_parser.dart`) and the proxy
(`backend/`) are both tested against the JSON files in this folder; that is
the one deliberate second copy of the rules, because Dart and TypeScript
cannot share code. Change a rule here and in both places in the same PR.

## Request

```
POST {base}/api/estimate?locale=vi
Content-Type: image/jpeg
X-SnapCal-Client: android/{appVersion}
X-SnapCal-Session: {session token}  (from POST /api/session, see below)
X-SnapCal-User: {appUserId}         (required, see below)

<JPEG bytes, at most 1,048,576>
```

`locale` is the app language, whitelisted to `en`, `vi`, `id`, `es`, `pt`;
anything else is treated as `en`. Item names come back in that language.

A request needs a valid `X-SnapCal-Session` for the same `X-SnapCal-User`;
otherwise it is `unauthorized`. For debug builds only, the proxy also accepts
`X-SnapCal-Dev-Token` while its env has `ALLOW_DEV_TOKEN=1`. That token ships
in the debug APK, so it is not a secret.

`X-SnapCal-User` is the RevenueCat app user ID: 8 to 100 characters from
`A-Z a-z 0-9 $ : . _ -`. Missing or anything else is `bad_request`. The proxy
counts scans against it and stores only a keyed hash.

Free users get 2 estimates per UTC day, Pro users 8 a day and 150 a month. The
proxy decides which by asking RevenueCat about `X-SnapCal-User`; a client cannot
claim it. A new purchase can take 1 minute to count, and if RevenueCat cannot be
asked, its last Pro answer (up to 24 hours old)
stands, else the user gets the free limit. Only a returned estimate counts; `not_food` and errors do
not. There is also a daily attempt limit per IP address (IPv6: per /64 network) that counts every try.

The app reads at most 64 KiB of any response body (SNC-07c) and treats a longer
one as a `server` failure; the proxy never sends more than that.

## Session

```
POST {base}/api/session
Content-Type: application/json
X-SnapCal-User: {appUserId}

{"integrityToken":"<Play Integrity standard API token>"}
```

The integrity token is requested with `requestHash` = base64url, without
padding, of SHA-256 of the UTF-8 text `snapcal-session-v1\n{appUserId}` (the app
sends the text to `PlayIntegrity.kt`, which hashes it). Test vector: ID
`snapcal-debug-user` gives `U34g33U6BK27jN7EiuOHiIF_tpGjqKw3VXMGzzi0wGA`.

200: `{"token":"v1.…","expiresIn":3600}`. The token is opaque to the app, bound
to that user ID and kept in memory only. On a 401 from `/api/estimate` the app
gets a new one and resends once.

| code | HTTP | App failure |
|---|---|---|
| `integrity_refused` | 403 | integrity |
| `quota_exceeded` | 429 | server |
| `disabled`, `upstream_busy` | 503 | server |
| `upstream_timeout` | 504 | timeout |
| any other | | server |

`upstream_busy` here means Google's daily Play Integrity quota is used up.
`quota_exceeded` here is only the per-address limit on this endpoint (IPv6: per
/48), so the app shows "try again later", never the used-up-scans message.

## 200 responses

Success:

```json
{"v":1,"status":"ok","confidence":"medium","items":[
  {"name":"Phở bò","grams":[350,450],"kcal":[420,560],
   "protein":[25,35],"carbs":[50,65],"fat":[10,18]}]}
```

- `v` is the integer `1`. `confidence` is `low`, `medium` or `high`.
- `items` has 1 to 12 entries. Every amount is a pair `[low, high]` of JSON
  numbers.
- The proxy never sends totals; the app sums the items.

Not food (or a photo the model cannot read):

```json
{"v":1,"status":"not_food"}
```

## Rules the receiver applies

| Rule | Value |
|---|---|
| Swapped pair (`[high, low]`) | repaired by the app |
| Negative or non-finite number | rejected |
| `grams` above | 3000 (per item) |
| `kcal` above | 5000 (per item) |
| `protein`, `carbs` or `fat` above | 500 (per item) |
| More than 12 items, no items, missing field, wrong `v`, bad `status` | rejected |
| Name | trimmed, cut at 80 characters, item dropped if empty (none left = not food) |

A rejected body is a `server` failure in the app and `bad_model_output` (502)
on the proxy. After acceptance the app widens every range to at least +-20%
around its midpoint and rounds outward (kcal 10, grams 5, macros 1).

## Errors

Non-2xx with `{"error":{"code":"<code>"}}`:

| code | HTTP | App failure |
|---|---|---|
| `bad_request` | 400 | server |
| `unauthorized` | 401 | server |
| `integrity_refused` | 403 | integrity |
| `payload_too_large` | 413 | server |
| `unsupported_media_type` | 415 | server |
| `unrecognised` | 422 | notFood |
| `quota_exceeded` | 429 | quota |
| `misconfigured` | 500 | server |
| `upstream_error` | 502 | server |
| `bad_model_output` | 502 | server |
| `disabled` | 503 | server |
| `upstream_busy` | 503 | server |
| `upstream_timeout` | 504 | timeout |

`quota_exceeded` means this user or IP address is over a limit. `disabled` means
scanning is off for everyone: switched off, the daily spend cap is reached, or
the counter store cannot be reached.

No connection at all is a `network` failure. Anything non-2xx that is not this
shape, or a 2xx that does not parse, is `server`.

## Fixtures

| File | Meaning | App outcome |
|---|---|---|
| `ok_pho.json` | two items | success |
| `ok_rice_plate.json` | one-point ranges, swapped pair, padded name, blank-name item | success (widened, repaired, blank dropped) |
| `not_food.json` | not food | notFood |
| `error_quota.json`, `error_timeout.json`, `error_unauthorized.json` | error bodies (HTTP status in the table above) | not a 200 body: `server` if parsed as one |
| `bad_missing_kcal.json`, `bad_negative.json`, `bad_grams_too_large.json`, `bad_wrong_version.json` | off-contract 200 bodies | server |

The proxy and the app never log or store the photo.
