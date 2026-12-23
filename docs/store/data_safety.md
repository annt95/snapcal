# SnapCal — Google Play Data Safety Answer Sheet (draft)

> Food recognition is cloud AI through our proxy (decided in `docs/pipeline/00-brief.md`),
> so this sheet describes that design. Re-check the final wording before Play submission.

Because SnapCal ships **RevenueCat (`purchases_flutter`)**, the form can **never** say
"No data collected", in either variant.

---

## Always

### Financial info → Purchase history
- **Collected:** Yes · **Shared:** No (RevenueCat / Google Play Billing act as service providers)
- **Processed ephemerally:** No (kept to verify subscriptions and Restore purchases)
- **Required or optional:** Optional (only when the user buys or restores)
- **Purposes:** App functionality (unlocking SnapCal Pro)

### Device or other IDs
- **Collected:** Yes (anonymous RevenueCat App User ID; also sent to our proxy with each scan)
- **Shared:** No · **Required:** Required for RevenueCat and for scanning
- **Processed ephemerally:** No (the proxy keeps a keyed hash for the scan limits, see below)
- **Purposes:** App functionality (entitlement check, scan limits); Fraud prevention,
  security and compliance (limiting abuse of the paid AI service)

### Meal log, targets, age gate answer
- Stored **only on the device**. Not sent anywhere, so **not declared**.
  If a later feature syncs or backs up the log, update this sheet in the same PR.

### Camera
- `CAMERA` is asked only when the user opens the in-app camera. No microphone
  (`RECORD_AUDIO` removed). Camera hardware is `required="false"`.

### Encryption and deletion
- All network traffic uses HTTPS/TLS.
- No accounts, so no account deletion. Meal log is deleted with app data / uninstall.

---

## Meal photo through our backend proxy

The app sends the meal photo (a JPEG of at most 1 MiB, no EXIF / GPS) over HTTPS to **our
proxy** (Vercel Functions, Singapore region), which forwards it to **Google Gemini** to
produce the estimate and returns the result to the device. The proxy stores nothing and
never logs the photo or the response body.

### Photos and videos → Photos
- **Collected:** Yes (the meal photo the user chooses to scan)
- **Shared:** No. Google acts as our service provider on the paid Gemini tier. An re-checks
  Google's paid-tier data terms (retention, no training on prompts) before submission; if
  they allow either, answer **Shared: Yes**.
- **Processed ephemerally:** Yes (proxy stores nothing; the result is returned and kept
  only on the device)
- **Required or optional:** Required to use the scan feature (manual entry works without it)
- **Purposes:** App functionality

### Health and fitness
- **Not collected:** the calorie and macro estimate is only returned to the device and
  stored there. TODO (An): confirm against Play's current definition of Health info.

### Network logs on the platform
- Vercel's platform logs record the request's IP address, path and query string (the query
  holds only the app language) and the status for a limited time. They never contain the
  photo. Mention this in the privacy policy and check it against the form before
  submission (App activity / Device or other IDs: not collected by us beyond this).

### Scan-limit counters
- The proxy stores, in Upstash Redis (our service provider), **HMAC-SHA256 hashes** of the
  RevenueCat App User ID and of the IP address (IPv6: its /64 prefix) with a scan count. Never the raw values and
  never the photo.
- Kept: daily counters 48 hours after the last scan; the monthly Pro counter 35 days after
  the last scan.
- The App User ID is declared under Device or other IDs. TODO (An): confirm whether Play
  treats the hashed IP address as data to declare, and pick the Upstash region.

### Entitlement check on the proxy
- The proxy sends the App User ID to RevenueCat to ask whether it is Pro.
- It keeps the answer (pro or free) in Upstash under the keyed hash of the ID: 10 minutes for
  Pro, 1 minute for free. A Pro answer is also kept for up to 24 hours (never past the
  subscription's expiry) for when the proxy cannot get a fresh answer. It also counts these lookups per hashed IP address for 48 hours.

### Permissions
| Permission | Purpose |
|---|---|
| `android.permission.CAMERA` | In-app capture only |
| `android.permission.INTERNET` | Proxy (scan) and RevenueCat |
| `android.permission.ACCESS_NETWORK_STATE` | Connectivity checks |
| `com.android.vending.BILLING` | Google Play Billing |

Marketing copy must **not** say "photos never leave your phone".

---

## Never requested

`READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_MEDIA_VISUAL_USER_SELECTED`,
`READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE`, `MANAGE_EXTERNAL_STORAGE`,
`RECORD_AUDIO`. Photos come from the Android Photo Picker or the in-app camera; nothing is
saved to the gallery.

## Owner confirmation before Play submission

- Host the privacy policy at a public HTTPS URL and paste it in Play Console → **App content → Privacy policy**.
- Re-check RevenueCat's Google Play Data Safety guide (and the AI provider's or model SDK's data terms) before submitting.
- File the **Health apps** declaration in Play Console → App content.
