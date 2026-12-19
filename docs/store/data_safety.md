# SnapCal — Google Play Data Safety Answer Sheet (draft)

> **TODO:** pick Variant A or Variant B once `docs/pipeline/00-brief.md` decides how food
> is recognised, then delete the other one. Re-check the final wording before Play
> submission.

Because SnapCal ships **RevenueCat (`purchases_flutter`)**, the form can **never** say
"No data collected", in either variant.

---

## Common to both variants

### Financial info → Purchase history
- **Collected:** Yes · **Shared:** No (RevenueCat / Google Play Billing act as service providers)
- **Processed ephemerally:** No (kept to verify subscriptions and Restore purchases)
- **Required or optional:** Optional (only when the user buys or restores)
- **Purposes:** App functionality (unlocking SnapCal Pro)

### Device or other IDs
- **Collected:** Yes (anonymous RevenueCat App User ID)
- **Shared:** No · **Required:** Required for RevenueCat
- **Purposes:** App functionality (entitlement check)

### Meal log, targets, age gate answer
- Stored **only on the device**. Not sent anywhere in either variant, so **not declared**.
  If a later feature syncs or backs up the log, update this sheet in the same PR.

### Camera
- `CAMERA` is asked only when the user opens the in-app camera. No microphone
  (`RECORD_AUDIO` removed). Camera hardware is `required="false"`.

### Encryption and deletion
- All network traffic uses HTTPS/TLS.
- No accounts, so no account deletion. Meal log is deleted with app data / uninstall.

---

## Variant A — cloud AI through our backend proxy

Our app sends the meal photo to **our proxy**, which forwards it to the AI provider and
returns the estimate.

### Photos and videos → Photos
- **Collected:** Yes (the meal photo the user chooses to scan)
- **Shared:** No if the AI provider acts as our service provider under its terms (check
  the provider's data terms; if it may keep or train on photos, answer **Shared: Yes**)
- **Processed ephemerally:** Yes **only if** the proxy and provider do not store the photo
  (proxy must not log or keep images — confirm the provider's retention setting)
- **Required or optional:** Required to use the scan feature (manual entry works without it)
- **Purposes:** App functionality

### Health and fitness (to decide)
- TODO: decide with An whether meal / calorie estimates returned by the proxy count as
  "Health info" or "Fitness info". If the proxy only returns them and stores nothing,
  likely processed ephemerally; confirm with Play's current definitions.

### Extra for the entitlement check
- The proxy receives the anonymous RevenueCat App User ID to check Pro and the scan limit
  (already declared under Device or other IDs; add the proxy to the description).

### Permissions (Variant A)
| Permission | Purpose |
|---|---|
| `android.permission.CAMERA` | In-app capture only |
| `android.permission.INTERNET` | Proxy (scan) and RevenueCat |
| `android.permission.ACCESS_NETWORK_STATE` | Connectivity checks |
| `com.android.vending.BILLING` | Google Play Billing |

Marketing copy must **not** say "photos never leave your phone" in this variant.

---

## Variant B — on-device model

The photo is analysed **on the device**; it is never uploaded.

- **Photos and videos:** UNCHECKED (never transmitted).
- **Health and fitness:** UNCHECKED (estimates stay on the device).
- If the model or its runtime (e.g. a Google Play services module) sends diagnostics,
  declare **App info and performance → Diagnostics** like FitPix did for ML Kit; check
  that SDK's data disclosure.

### Permissions (Variant B)
| Permission | Purpose |
|---|---|
| `android.permission.CAMERA` | In-app capture only |
| `android.permission.INTERNET` | RevenueCat (and model download, if any) |
| `android.permission.ACCESS_NETWORK_STATE` | Connectivity checks |
| `com.android.vending.BILLING` | Google Play Billing |

Marketing copy may say "photos never leave your phone".

---

## Both variants — never requested

`READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_MEDIA_VISUAL_USER_SELECTED`,
`READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE`, `MANAGE_EXTERNAL_STORAGE`,
`RECORD_AUDIO`. Photos come from the Android Photo Picker or the in-app camera; nothing is
saved to the gallery.

## Owner confirmation before Play submission

- Host the privacy policy at a public HTTPS URL and paste it in Play Console → **App content → Privacy policy**.
- Re-check RevenueCat's Google Play Data Safety guide (and the AI provider's or model SDK's data terms) before submitting.
- File the **Health apps** declaration in Play Console → App content.
