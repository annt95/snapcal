# Phase 0 — scaffold change report

Branch `phase-0-scaffold`. SnapCal skeleton copied from FitPix (`annt95/fitpix`,
Flutter 3.41.7). Written without a Flutter/Dart SDK in the agent environment:
nothing here has been through `flutter pub get`, `gen-l10n`, `dart format`,
`flutter analyze` or `flutter test` yet. CI on the PR is the first real check.

## Copied from FitPix (renamed `fitpix` → `snapcal`, `FitPix` → `SnapCal`)

- Root: `.gitignore`, `.metadata`, `analysis_options.yaml`, `l10n.yaml`,
  `pubspec.lock` (as is, see Risks).
- `.github/dependabot.yml`, `.github/workflows/ci.yml` (jobs `analyze-and-test`
  and `android-verify`; SHA-pinned actions, `permissions: contents: read`,
  Flutter 3.41.7).
- `android/`: Gradle (Kotlin DSL), wrapper, `key.properties` signing with the
  fail-fast check, R8 release config, manifests, launch/splash resources.
- `lib/core/`: `theme.dart` (new seed colour), `router.dart` (rewritten for
  SnapCal routes), `prefs.dart`, `killable_isolate.dart`, `bytes_format.dart`,
  `platform/{platform_channel,url_opener,picker_service}.dart`.
- `lib/features/pro/**`: entitlement, free limits, paywall source, RevenueCat
  service, Pro controller, paywall, `open_paywall`, settings, privacy screen.
- Tests: `test/core/*`, `test/core/platform/*`, `test/features/pro/**`
  (entitlement, free limits, paywall source, RevenueCat service, paywall
  screen/route, Pro controller, settings), `test/architecture_test.dart`,
  `test/l10n_test.dart`, `test/l10n_parity_test.dart`, `test/helpers/fakes.dart`.

## Changed

- Package `snapcal`; `namespace` / `applicationId` `com.snapcallabs.snapcal`;
  `MainActivity` at `android/app/src/main/kotlin/com/snapcallabs/snapcal/`;
  app label SnapCal; platform channel `snapcal/platform`.
- `MainActivity` keeps only `openUrl` (Manage subscription).
- Free limits: one counter, `ScanCounter` / `ScanCounterController`
  (`scanCounterProvider`), `kFreeScansPerDay = 3`, `ProFeature.unlimitedScans`.
  Same midnight / clock-rollback rule as FitPix. Prefs key `scan_counter`.
- `PaywallSource`: `settings`, `home`, `scan_limit`, `unknown`.
- Paywall benefits: unlimited AI meal scans, calorie estimate per meal.
- `PickerService.pickMealPhoto(MealPhotoSource.camera | gallery)` via
  image_picker (Photo Picker on, original bytes).
- New `lib/features/home/presentation/home_screen.dart` (Today card "No meals
  yet", "Snap a meal" → camera / gallery sheet, free scans left, Go Pro,
  Settings; no scans left → paywall `scan_limit`) and `meal_preview_screen.dart`
  ("Coming soon: AI estimate" with the picked photo). Scans are not consumed
  yet: that belongs to the AI estimate ticket.
- l10n: 61 keys in `lib/l10n/app_{en,vi,id,es,pt}.arb` (paywall/settings copy
  from FitPix, new home/meal keys translated). `app_localizations*.dart`
  written by a script that reproduces gen-l10n 3.41.7 + `dart format` output;
  the script was checked against FitPix's ARBs and produced FitPix's committed
  files byte for byte.
- `assets/legal/privacy_policy.md`: SnapCal DRAFT (nothing uploaded yet).
- `architecture_test.dart`: permission allow-list is CAMERA, BILLING (required)
  plus INTERNET, ACCESS_NETWORK_STATE, DYNAMIC_RECEIVER (allowed); no storage
  write; no ML Kit; nothing imports `package:image` or `package:camera` yet.
- CI: `dart format` runs on `lib test` only; AAB check keeps the build but drops
  the FitPix face-detector/size checks.
- New tests: `test/features/home/home_screen_test.dart`, rewritten
  `test/core/platform/picker_service_test.dart`.

## Removed

- Editor, batch, remove background, ID photo, onboarding features and their
  tests; ID export quota, watermark/HEIC/target-size/batch gates and paywall
  sources; strip-metadata and onboarding prefs.
- Dependencies `flutter_image_compress`, `gal`, `share_plus`, all ML Kit
  packages, `sensors_plus`; ML Kit Gradle deps and manifest meta-data;
  `WRITE_EXTERNAL_STORAGE`.
- CI workflows `pages.yml`, `release.yml`, `emulator-tests.yml`; store graphics,
  site, release and tracking-docs tests; `integration_test/`, `tool/`.

## Risks CI may catch

- Formatting was done by hand to `dart format` 3.x rules; a line that should
  join or split differently fails `--set-exit-if-changed`. Fix: run
  `dart format lib test` and commit.
- `pubspec.lock` still lists the dropped packages; `flutter pub get` rewrites
  it (CI does not enforce the lock). Commit the regenerated lock.
- `picker_service_test.dart` overrides
  `ImagePickerPlatform.getImageFromSource` (image_picker_platform_interface
  2.11.2): signature checked against upstream source, not compiled.
- Merged-manifest allow-list: exact set from RevenueCat/billing/camera plugins
  unverified; the test requires only CAMERA and BILLING.
- Launcher icons / splash are still FitPix artwork (placeholders).
- `key.properties` error message still points to `docs/release.md`, which does
  not exist in this repo yet.
- `camera`, `image`, `path_provider` are declared but not imported yet (used by
  later tickets).

## Decisions for An

- Confirm applicationId `com.snapcallabs.snapcal` (cannot change after the
  first Play upload) and the "SnapCal Labs" name in the privacy policy.
- Free tier of 3 AI scans a day (`kFreeScansPerDay`).
- Lifetime plan: keep, drop or cap (AI cost per scan).
- Paywall benefit copy and the privacy policy text before the AI ticket.
- RevenueCat key: pass `--dart-define=RC_ANDROID_KEY=...` at build time; no
  key is in the repo.
- New icon/splash artwork.
