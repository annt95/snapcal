# SnapCal: Android release and signing guide

How An builds, checks and uploads a signed release bundle (`.aab`) for Google Play
(`com.snapcallabs.snapcal`). Nothing in this guide puts a secret in the repo.

## 0. Before you start

Do not release **publicly** before:

- **Play Integrity works** on an install from Play: the Vercel log line with
  `"route":"session"` says `ok` (`backend/README.md`, "Play Integrity").
- `ALLOW_DEV_TOKEN` is **not** set on Vercel. While it is `1`, the dev token bypasses Play
  Integrity.
- The proxy is deployed with its env values, Upstash Redis and a Google Cloud budget alert
  (`backend/README.md`), on a Vercel plan that allows commercial use and with Upstash on
  pay-as-you-go.
- You have checked the Play Integrity quota against the users you expect, and asked for more
  if needed (`backend/README.md`, "Quota").
- RevenueCat's sandbox testing access is restricted (`backend/README.md`, "Pro check").
- `assets/legal/privacy_policy.md` is no longer marked DRAFT.
- `docs/store/data_safety.md` has no open TODO, and the native-speaker reviews in
  `TASKS.md` are done.

Needed before photo scans work on **internal testing** (`backend/README.md`, "Play
Integrity" > "Setup"):

- A Google Cloud project with the Play Integrity API, **linked** to the app in Play Console.
  Note its project number for the build. If Play Console does not offer the link before the
  app has a bundle, upload one to internal testing first, then link it.
- A service account in that project; its key on Vercel as `GOOGLE_SERVICE_ACCOUNT_JSON`,
  plus `PROXY_TOKEN_SECRET`. The proxy is deployed from a `main` that has `/api/session`.
- Upstash Redis added to the Vercel project (the proxy refuses scans without it), the other
  env values from `backend/README.md`, and `ESTIMATE_ENABLED=1`.
- The privacy policy is at a public URL and entered in Play Console. The app asks for
  `CAMERA`, and Play may refuse a bundle with that permission when the URL is missing.

## 1. Create the upload keystore (once, An only)

Keep it outside the repository, with an offline backup of the file and both passwords.
`*.jks`, `*.keystore` and `key.properties` are in `.gitignore`. Let `keytool` ask for the
passwords, so they do not end up in the shell history.

```powershell
New-Item -ItemType Directory -Force "$HOME\keystores"
```

```powershell
keytool -genkeypair -v -keystore "$HOME\keystores\snapcal-upload.jks" -alias snapcal-upload -keyalg RSA -keysize 2048 -validity 10000
```

Use a different keystore from FitPix. New apps use Play App Signing: Google holds the app
signing key, and a lost upload key can be replaced.

## 2. Create `android/key.properties` (never committed)

```properties
storePassword=<YOUR_STORE_PASSWORD>
keyPassword=<YOUR_KEY_PASSWORD>
keyAlias=snapcal-upload
storeFile=C:/Users/<you>/keystores/snapcal-upload.jks
```

Use forward slashes in `storeFile`. A release build stops when this file is missing
(`android/app/build.gradle.kts`); it never falls back to debug signing.

## 3. Build

Raise `version` in `pubspec.yaml` first: Play refuses a build number it has already seen.

| `--dart-define` | Value | If left out |
|---|---|---|
| `SNAPCAL_PROXY_URL` | `https://` address of the proxy | Release builds say estimates are not available |
| `SNAPCAL_CLOUD_PROJECT_NUMBER` | Number of the linked Google Cloud project | Release builds say estimates are not available |
| `RC_ANDROID_KEY` | RevenueCat **public** Android SDK key (`goog_…`), never a secret `sk_…` key | No purchases, and scans fail: the proxy needs the app user ID |
| `APP_VERSION` | Same as `version` in `pubspec.yaml` | Settings shows `dev` |

```powershell
flutter build appbundle --release --dart-define=SNAPCAL_PROXY_URL=<PROXY_URL> --dart-define=SNAPCAL_CLOUD_PROJECT_NUMBER=<PROJECT_NUMBER> --dart-define=RC_ANDROID_KEY=<GOOG_KEY> --dart-define=APP_VERSION=1.0.0+1
```

Everything passed with `--dart-define` can be read from the finished app, and the command
stays in the PowerShell history. Only pass values that are safe to expose; none of these is
a secret.

`SNAPCAL_PROXY_TOKEN` (the dev token) is for `flutter run` debug builds only, while the
proxy has `ALLOW_DEV_TOKEN=1`. Release builds ignore it; do not pass it. If an earlier
build carried it, change `PROXY_DEV_TOKEN` before turning the dev token on again.

Output: `build/app/outputs/bundle/release/app-release.aab`, shrunk by R8. Keep
`build/app/outputs/mapping/release/mapping.txt` of every upload, to read crash reports.

## 4. Check permissions

After a release build, this checks the merged manifest against the allow-list:

```powershell
flutter test test/architecture_test.dart
```

The output must not contain `NOTICE:` (that means the merged manifest was not found and the
check was skipped). No `READ_MEDIA_*`, storage or microphone permission may appear.

## 5. Smoke test on a real phone

Upload to internal testing first (section 6): Play needs an uploaded build before you can
create the products. Then set up: Play products (weekly, yearly with trial), licence testers, the RevenueCat
project with its `REVENUECAT_*` values on Vercel, and `ESTIMATE_ENABLED=1`.

CI proves that the release build compiles with R8, not that it runs. **Install the build
from Play's internal testing track** (the tester opt-in link), signed in as a licence
tester. A sideloaded APK, or one from `flutter run` or CI, cannot scan: Play Integrity
refuses it. So do rooted or uncertified devices and ordinary emulators. Check:

1. Launcher icon (also themed, Android 13+) and splash, light and dark.
2. Onboarding: 18+ gate, disclaimer, optional target with the 1,200 kcal floor, help link.
3. Camera asks for permission only when opened; the photo picker needs none.
4. A scan returns a range with the estimate label; correct a portion; save it to the log.
5. Day summary, week chart, favourites, manual entry, hide-numbers mode.
6. Free plan: the third scan of the day opens the paywall.
7. Paywall: weekly and yearly with Play's real prices, trial text only when eligible, no
   lifetime plan. Buy, restore, and see the plan in Settings.
8. Wait a minute after buying (the proxy remembers "free" for 1 minute). As Pro, a third scan works, and the Vercel log line says `"plan":"pro"`.
9. Aeroplane mode: the scan shows the network message; the log still works.

If R8 strips something at runtime, add one targeted `-keep` rule with a comment in
`android/app/proguard-rules.pro` and test again.

## 6. Upload

Upload the `.aab` to the internal testing track first. The applicationId
`com.snapcallabs.snapcal` is permanent after this first upload. Store texts are in
`docs/store/listing/`, the 512 px icon in `docs/store/graphics/`, the Data Safety answers in
`docs/store/data_safety.md`. Before closed testing, open testing or production, complete
the Play health apps declaration too.

## Rollback

Play cannot take back an installed version. Halt the rollout in Play Console, then upload a
fixed build with a higher build number. To stop AI spending at once, set
`ESTIMATE_ENABLED=0` on Vercel and redeploy: scans answer 503, the rest of the app works.
