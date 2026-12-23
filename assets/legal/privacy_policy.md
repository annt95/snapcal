# SnapCal Privacy Policy

DRAFT. Must be reviewed and finalised before release (Phase 4).

Last updated: 2026-12-24

## Your meal photos

- To estimate a meal, SnapCal sends the photo you scan over HTTPS to our server (hosted on Vercel, Singapore region), which passes it to Google Gemini to produce the estimate. We do not store the photo and we do not log it; the estimate is returned to your phone. Google keeps the photo and the estimate for up to 55 days, only to detect and prevent misuse of its service (this can include training its misuse filters); authorised Google employees may look at content that was flagged. Google does not use them to improve its products. Your meal log stays on your phone, unless you export it yourself (see Meal log export).
- To limit the number of scans and prevent abuse, each scan also sends an anonymous app-user identifier. Our server keeps a scrambled (keyed hash) form of that identifier and of your IP address (for IPv6, only its network prefix) with a scan count, in a database run by Upstash on our behalf. Daily counts are deleted 48 hours after your last scan and monthly counts 35 days after it. The identifier and IP address are not stored there in readable form. To apply the right limit, our server sends the identifier to RevenueCat to ask whether it has SnapCal Pro, keeps the yes or no answer under the scrambled identifier for up to 10 minutes (a yes for up to 24 hours, used only when we cannot get a fresh answer from RevenueCat), and counts these checks per scrambled IP address for 48 hours.
- Before scanning, SnapCal uses Google's Play Integrity API to check that the app was installed from Google Play and runs on a genuine Android device. Google processes a scrambled (hashed) form of your anonymous app-user identifier, the app's package name, version and signing certificate, your Google Play licence status and device attestation data; it encrypts this data, does not pass it to third parties and deletes it after a fixed retention period. Our server receives Google's result, does not store it, and counts these checks per scrambled IP address for 48 hours. If the check does not pass, photo scans are unavailable; the rest of the app keeps working.
- Our hosting platform keeps ordinary request logs (IP address, time, request path and the app language) for a limited time. They never contain your photo.
- SnapCal does not require an account.
- Photos you choose from your gallery are picked with the Android Photo Picker, so SnapCal never gets access to the rest of your photos.

## Who receives data

These companies receive data so that SnapCal can work:

- Google (Gemini): the meal photo, the language you use in the app, and the estimate.
- Vercel: hosts our server; keeps the ordinary request logs described above.
- Upstash: keeps the scrambled scan counts and SnapCal Pro answers described above.
- RevenueCat: subscriptions and Pro screen statistics, described below.
- Google Play: handles your payment under Google's own privacy policy.

We do not sell data and we do not use it for advertising. All data is sent over encrypted connections (HTTPS).

## Meal log export

- You can save your meal log as a CSV file from Settings. You choose where the file goes, and SnapCal does not send it to us. If you choose a cloud folder, that cloud service receives the file under its own privacy policy.
- The file is not protected: anyone who can open it can read your meals.

## Camera

- SnapCal uses the camera only when you tap Take a photo. Android asks for your permission first, and you can choose a photo from your gallery instead.
- Nothing is recorded and SnapCal never uses the microphone.

## Third-party services used by SnapCal

SnapCal does not include advertising SDKs or third-party analytics SDKs. The only usage statistic SnapCal records, how often the Pro screen is shown and which feature opened it, goes to RevenueCat.

**RevenueCat & Google Play Billing (SnapCal Pro subscriptions)**

- When you open SnapCal, RevenueCat creates or reads an anonymous app-user identifier. If you view or purchase SnapCal Pro, RevenueCat and Google Play Billing process purchase receipts, subscription status, and an anonymous app-user identifier so your Pro entitlement works across reinstalls and offline.
- Pro screen statistics: when the Pro screen shows plans, SnapCal tells RevenueCat that it was shown and which feature opened it (for example "scan limit"); when you start a purchase, the same feature name is stored with your anonymous RevenueCat identifier. Only a fixed list of feature names is sent, never photos. You can turn this off in Settings → Pro screen statistics; turning it off does not affect purchases and does not delete data already sent.
- SnapCal never sees your payment card or Google account credentials.

## Data deletion

Your meal log, targets and settings are only on your phone: delete entries in the app, or clear the app's data or uninstall SnapCal to remove everything. Files you exported stay where you saved them until you delete them. The counts on our server are deleted by themselves after the times given above. We cannot look up or delete a single photo at Google, because we keep no link between you and a photo; it is deleted after the 55 days.

To ask for deletion of the RevenueCat records linked to your purchases, contact us and include your Google Play order number (it starts with GPA.) so we can try to identify them. If you have no order number, contact us with the purchase date and the Google account email shown on the Play receipt. Records from an install that never purchased are linked only to a random identifier we cannot match to you; uninstalling stops them.

## Children

SnapCal is for adults aged 18 and over.

## Contact

For privacy questions, contact SnapCal Labs, the developer of SnapCal, via the support email listed on the Google Play Store page.
