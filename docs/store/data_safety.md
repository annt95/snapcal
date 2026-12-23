# SnapCal — Google Play Data Safety Answer Sheet

> Food recognition is cloud AI through our proxy (decided in `docs/pipeline/00-brief.md`),
> so this sheet describes that design. Re-check the final wording before Play submission.

Because SnapCal ships **RevenueCat (`purchases_flutter`)**, the form can **never** say
"No data collected".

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

### App activity → App interactions
- **Collected:** Yes. When the Pro screen shows plans, RevenueCat is told that it was shown
  and which feature opened it; when a purchase starts, the same feature name is stored with
  the anonymous RevenueCat App User ID. Fixed list of names, no free text.
- **Shared:** No (RevenueCat is our service provider)
- **Processed ephemerally:** No
- **Required or optional:** Optional (Settings → Pro screen statistics turns it off)
- **Purposes:** Analytics

### Meal log, targets, age gate answer
- Stored **only on the device**. Not sent anywhere, so **not declared**.
  If a later feature syncs or backs up the log, update this sheet in the same PR.

### Meal log export (CSV)
- Only when the user taps Settings → Export your log (CSV). The app writes one file to the
  place the user picks in Android's own "save as" screen (`ACTION_CREATE_DOCUMENT`). We never
  receive it, so it is **not declared**. No permission, and no copy stays in the app.
- The place can be a cloud folder: then the user's own cloud app uploads the file, not SnapCal.

### Food search
- On the device only, not declared. The search text is not sent, stored or logged, and
  the food tables are bundled with the app.

### Camera
- `CAMERA` is asked only when the user opens the in-app camera. No microphone
  (`RECORD_AUDIO` removed). Camera hardware is `required="false"`.

### Encryption and deletion
- All network traffic uses HTTPS/TLS.
- No accounts, so no account deletion. Meal log is deleted with app data / uninstall.

---

## Play Integrity (before a scan)

The app uses Google's Play Integrity API to check that a scan comes from the Play
install on a genuine device. Google documents what it collects
([data safety](https://developer.android.com/google/play/integrity/terms#data-safety)):
the request hash, the app's package name, version and signing certificate, the
Play licence status of the signed-in accounts, and device information including a
key attestation certificate and a device attestation token. Encrypted, not
transferred to third parties, deleted after a fixed retention period. We opt in
to no environment details.

- Our request hash is a SHA-256 of the App User ID with a fixed prefix.
- Our proxy receives the token, has Google decode it and keeps none of it. It
  logs only which check failed. It counts these calls per hashed IP address
  (IPv6: its /48 prefix) for 48 hours.
- **Device or other IDs:** already declared above. Add the purpose "Fraud
  prevention, security and compliance".
- TODO (An): decide with the current Play form whether the licence status and
  device attestation need their own rows.

---

## Meal photo through our backend proxy

The app sends the meal photo (a JPEG of at most 1 MiB, no EXIF / GPS) over HTTPS to **our
proxy** (Vercel Functions, Singapore region), which forwards it to **Google Gemini** to
produce the estimate and returns the result to the device. The proxy stores nothing and
never logs the photo or the response body.

### Photos and videos → Photos
- **Collected:** Yes (the meal photo the user chooses to scan)
- **Shared:** No. Google processes it for us as a service provider: on the paid Gemini tier
  prompts fall under Google's data **processor** addendum and are not used to improve its
  products ([terms](https://aistudio.google.com/docs/terms), checked 2026-12-23).
- **Processed ephemerally:** **No.** Our proxy stores nothing, but Google keeps prompts and
  output for 55 days to detect misuse, and authorised employees may review flagged content
  ([usage policies](https://aistudio.google.com/docs/usage-policies), checked 2026-12-23).
  This cannot be switched off on the Gemini API
  ([ZDR](https://aistudio.google.com/docs/zdr)).
- **Required or optional:** Required to use the scan feature (manual entry works without it)
- **Purposes:** App functionality

### Health and fitness
- **Not declared:** Play defines Health info as "information about a user's health, such as
  medical records or symptoms" ([Data safety](https://support.google.com/googleplay/android-developer/answer/10787469)).
  A meal photo and its calorie estimate are declared as Photos. The page does not mention
  calorie estimates, so this is our reading; An confirms it when filling in the form.

### Network logs on the platform
- Vercel's platform logs record the request's IP address, path and query string (the query
  holds only the app language) and the status for a limited time. They never contain the
  photo. Mention this in the privacy policy and check it against the form before
  submission (Device or other IDs).

### Scan-limit counters
- The proxy stores, in Upstash Redis (our service provider), **HMAC-SHA256 hashes** of the
  RevenueCat App User ID and of the IP address (IPv6: its /64 prefix; /48 for the session check) with a scan count. Never the raw values and
  never the photo.
- Kept: daily counters 48 hours after the last scan; the monthly Pro counter 35 days after
  the last scan.
- The App User ID and the hashed IP address are both declared under **Device or other IDs**:
  Play wants pseudonymous data declared when it can be linked to a user again. We never
  derive a location from the IP address, so location is not declared.
- TODO (An): pick the Upstash region (recommended: Singapore, next to the proxy).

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

- Check in Google AI Studio that the project behind `GEMINI_API_KEY` is on the **paid tier**
  (billing on). On the unpaid tier Google may use photos to improve its products, and then
  the Photos answers above, the privacy policy and the store listing are wrong.
- Host the privacy policy at a public HTTPS URL and paste it in Play Console → **App content → Privacy policy**.
- Re-check RevenueCat's Google Play Data Safety guide (and the AI provider's or model SDK's data terms) before submitting.
- File the **Health apps** declaration in Play Console → App content. Category: **Nutrition and Weight Management** ([list](https://support.google.com/googleplay/android-developer/answer/14738291)).
