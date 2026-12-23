# SnapCal — implementation plan (stage 2, sprint-01 Phase 1 + outline of Phases 2–4)

As of 2026-12-20. Input: `AGENTS.md`, `TASKS.md`, `docs/sprints/sprint-01.md`, `docs/pipeline/00-brief.md`, `docs/pipeline/phase-0-change-report.md`, `docs/store/data_safety.md`, the scaffold under `lib/` and `test/`, and An's decisions of 2026-12-20. There is no product SRS; the tickets and those decisions are the requirements.

## 0. Status of inputs

**Fixed by An (2026-12-20):** cloud AI through our own proxy; Gemini 3.1 Pro, paid tier; model ID only in proxy env `GEMINI_MODEL` (Google's model list shows only the preview ID `gemini-3.1-pro-preview` today); Vercel Functions in TypeScript in `backend/` (project `snapcal-proxy`, Root Directory `backend`, region `sin1`); key in env `GEMINI_API_KEY` (Sensitive), set by An; proxy URL reaches the app by `--dart-define`.

**Decided by An on 2026-12-23 (chat):** D2 to D7. See the notes in the table and `03-monetisation-decisions.md`. Where the text below says "PR stops for An" because of D2 to D6, that decision is now made; PRs with signing or secrets still stop for An. D1 was decided the same day.

**Decision list as planned. Ask An about open items, never choose.** The plan works under the defaults shown. Any PR that needs one of these lists it under "Decisions An needs to make" and is not merged.

| # | Decision | Default used while it was open | First PR blocked by it |
|---|---|---|---|
| D1 | applicationId (SNC-04): **decided 2026-12-23** | `com.snapcallabs.snapcal` stays in Gradle as it is | Phase 4 signing / first upload |
| D2 | Lifetime plan: **decided, dropped at launch** | Paywall unchanged | Phase 3 paywall |
| D3 | Scan limits: **decided, free 2 / day; Pro 8 / day, 150 / month** | App `kFreeScansPerDay = 3` (scaffold value), no Pro cap | Phase 3 limits |
| D4 | Daily spend cap: **decided, 10 USD** | Kill switch env only, no automatic cap | Phase 3 kill switch |
| D5 | Quota counter store: **decided, Upstash Redis via Vercel Marketplace, over REST** | None: Phase 1 has no server counters | Phase 3 quotas |
| D6 | Dev dependencies for `backend/` (`typescript`, `@types/node`): **approved** | Proposed in SNC-07b | SNC-07b merge |
| D7 | Help-resources URL: **the default for now, An revisits later** | `https://findahelpline.com` (international helpline directory) | SNC-11 merge (non-blocking: An confirms in the PR) |

**Cost warning (repeat in every Phase 3 PR):** about 0.01–0.03 USD per scan with Gemini 3.1 Pro (not verified), 7–20 times the Flash-Lite figure in the brief. At 0.02 USD and 5 scans a day a Pro user costs about 3.00 USD a month, while a yearly subscriber nets about 0.71 USD a month. **The yearly plan loses money at normal use** unless the caps (D3) are tight or the model changes. The proxy logs token counts per call (SNC-07b) so An can replace this estimate with measured cost and revisit D2–D4.

**SNC-07 is split** into SNC-07a (app domain), SNC-07b (backend), SNC-07c (app HTTP). The split is already recorded in `docs/sprints/sprint-01.md` and `TASKS.md` (PR #5). The Phase 1 `TASKS.md` line "AI estimate…" is ticked in SNC-07c.

## 1. Cross-cutting decisions

### 1.1 Feature folders and who may import what

| Folder | Holds | Imported by |
|---|---|---|
| `lib/features/capture/` | photo preparation (isolate) | estimate, home |
| `lib/features/estimate/` | estimate domain (ranges, result model, parser, portion maths), estimators, result screen | meal_log, summary, home |
| `lib/features/meal_log/` | log entry model, file store, controller | summary, home, estimate (save button) |
| `lib/features/summary/` | daily sum, Today card | home |
| `lib/features/onboarding/` | age gate, disclaimer, target validation and screens | router, settings |
| `lib/core/widgets/medical_disclaimer.dart` | the one disclaimer widget | result, onboarding, settings |
| `contract/estimate/` (repo root) | app↔proxy wire format: `README.md` + JSON fixtures | app tests and backend tests |

Domain files stay Flutter-free (`architecture_test.dart` "domain files import no Flutter" already covers new `/domain/` folders). Cross-feature imports are allowed only in the direction of the "Imported by" column; nothing imports `presentation/` of another feature except routes in `lib/core/router.dart`.

### 1.2 One authority per rule

| Rule | The single place | Everyone else must |
|---|---|---|
| Minimum range width (±20%) and outward rounding | `lib/features/estimate/domain/nutrient_range.dart` `NutrientRange.widened()` | call it; never widen or round ranges themselves |
| Portion scaling | `lib/features/estimate/domain/portion.dart` `scaleItem()` | call it |
| Meal totals (sum of item ranges) | `lib/features/estimate/domain/meal_estimate.dart` `MealEstimate.totals` | read it; the model's own totals are never requested or trusted |
| Daily totals | `lib/features/summary/domain/daily_summary.dart` `summarise()` | call it; it uses `NutrientRange.operator +` |
| Wire format app↔proxy | `contract/estimate/README.md` + fixtures | the app parser and the proxy serialiser are both tested against the same fixture files (the one unavoidable second copy: TypeScript and Dart cannot share code) |
| Model output contract (schema + numeric bounds) | `backend/src/validate.ts` `validateModelOutput()` | the app does not re-check bounds; it only re-orders and widens |
| How a range is shown ("450–600 kcal"), and whether it is hidden | `lib/features/estimate/presentation/range_format.dart` `RangeFormatter` | every screen calls it; enforced by an architecture test (only this file uses `l.kcalRange(` / `l.gramsRange(`) |
| Scan counting | existing `ScanCounterController` in `lib/features/pro/presentation/pro_controller.dart` | only `EstimateController.run` calls `tryConsume`; Home keeps calling `remainingToday()` |
| Pro gate | existing `isAllowed()` in `lib/features/pro/domain/free_limits.dart` | unchanged |
| Local date key | existing `localDateKey()` in `lib/features/pro/domain/free_limits.dart` | meal log and summary import it; no second date helper |
| Target validation (1,200 kcal rule) | `lib/features/onboarding/domain/target_rules.dart` `checkTarget()` | onboarding and Settings both call it |
| Error → message | `lib/features/estimate/presentation/estimate_error_text.dart` `estimateErrorText()` | screens call it; no `switch` on failure kinds elsewhere |
| SharedPreferences keys | existing `lib/core/prefs.dart` `AppPrefs` | new keys are added there only (already enforced by test) |

### 1.3 Isolates, network, permissions

- Image decode/resize/encode runs only in `lib/features/capture/data/photo_prep_worker.dart`, called only through `runKillable` from `photo_prep_service.dart`.
- The only network client in `lib/` is `lib/features/estimate/data/http_meal_estimator.dart`, using `dart:io` `HttpClient`. `package:http` is only transitive in `pubspec.lock`; importing it would make it a direct dependency (needs An's approval) for no gain.
- No new Flutter dependency in any Phase 1 PR. `image`, `image_picker`, `path_provider` are already in `pubspec.yaml`.
- No `READ_MEDIA_*` / storage permission, ever. INTERNET becomes an explicit manifest permission in SNC-07c (today it only arrives merged from RevenueCat).

### 1.4 Localisation workflow until SNC-12

`test/l10n_parity_test.dart` requires the same key set in all five ARBs. Every feature PR adds its new keys to `app_en.arb` **and** copies the English value into `app_vi.arb`, `app_id.arb`, `app_es.arb`, `app_pt.arb`, then runs `flutter gen-l10n`. SNC-12 replaces every non-en value that still equals the en value. Keys below are given in English only.

### 1.5 Responsible-design guards (added in SNC-08, extended later)

New `test/responsible_design_test.dart`:
- every value in `lib/l10n/app_en.arb` matches none of `\bbad\b`, `cheat`, `guilt`, `fail(ed)?\b` (allow-list: existing purchase-failure keys `paywallPurchaseFailed`, `paywallRestoreFailed` — they are about payments, not food), `over budget`, `exceed`, `too much`, `streak`, `reward`, `badge`;
- no file under `lib/features/{estimate,meal_log,summary,onboarding}/presentation/` contains `Colors.red`, `colorScheme.error`, `Colors.redAccent`;
- `kcalRange(` and `gramsRange(` appear only in `range_format.dart`.

---

## Phase SNC-06 — capture and prepare the photo

**Closes:** SNC-06 and Phase 1 line "Capture / import". **Ships alone:** Home → camera or Photo Picker → prepared JPEG shown on the existing preview screen with its size.

### Decision: let Android decode first, then the isolate
`PickerService.pickMealPhoto` passes `maxWidth: 2048, maxHeight: 2048, imageQuality: 92`. With any of these set, `image_picker_android` decodes the photo natively (HEIC included, which `package:image` cannot decode) and writes a JPEG of at most 2048 px. The isolate then reads that JPEG, bakes orientation, resizes to 1024 px, strips all metadata and encodes.
- *Rejected: original bytes straight into the isolate* (current scaffold). A 50 MP camera photo decodes to ~200 MB RGBA in the Dart isolate (OOM on low-end phones) and HEIC from the gallery would fail to decode.
- *Rejected: let image_picker do everything (maxWidth 1024).* It copies EXIF (including GPS) into its output and does not guarantee the 1 MB cap or orientation baking; we would still need the isolate, so we keep one well-tested place.

### Files
- `lib/core/platform/picker_service.dart` — `pickMealPhoto` passes the three parameters above as named constants `kPickerMaxEdge = 2048`, `kPickerQuality = 92`. Doc comment updated (no longer "original bytes"). Camera flow: image_picker's `ImageSource.camera` launches the system camera intent; CAMERA is requested at that moment by the plugin. No microphone (manifest already removes `RECORD_AUDIO`).
- New `lib/features/capture/domain/prepared_photo.dart` — `class PreparedPhoto { final Uint8List jpeg; final int width; final int height; }` and `enum PhotoPrepFailure { unreadable, tooLarge }` + `class PhotoPrepException`. Constants: `kUploadMaxEdge = 1024`, `kUploadMaxBytes = 1024 * 1024`, `kJpegQualities = [80, 70, 60, 50]`.
- New `lib/features/capture/data/photo_prep_worker.dart` — top-level pure function `PreparedPhoto preparePhotoSync(Uint8List input)`:
  1. `img.decodeImage(input)` → null ⇒ `PhotoPrepException(unreadable)`;
  2. `img.bakeOrientation(image)`;
  3. if `max(w,h) > kUploadMaxEdge`: `img.copyResize` so the long edge is 1024, `interpolation: img.Interpolation.average`;
  4. **strip metadata**: `image.exif = img.ExifData()` and drop ICC/text chunks (`image.iccProfile = null`, `image.textData = null`) — package:image re-writes EXIF on encode otherwise;
  5. encode JPEG with each quality in `kJpegQualities` until `≤ kUploadMaxBytes`; none fits ⇒ `PhotoPrepException(tooLarge)`. No Flutter import (runs in a plain isolate).
- New `lib/features/capture/data/photo_prep_service.dart` — `class PhotoPrepService { Future<PreparedPhoto> prepare(String path, {CancelToken? token}); }` Reads the file **inside** the isolate (`runKillable(() => preparePhotoSync(File(path).readAsBytesSync()), token: token)`; closure captures only `path`), then deletes the picker's cache file (`File(path).delete()`, errors ignored) so no copy of the photo stays on disk. `photoPrepServiceProvider`.
- `lib/features/home/presentation/home_screen.dart` — `_snapMeal`: after the pick, show a modal progress ("Preparing photo…") while `prepare` runs, then `context.push('/meal', extra: prepared)`; `PhotoPrepException` ⇒ SnackBar.
- `lib/core/router.dart` — `/meal` redirect checks `state.extra is! PreparedPhoto`.
- `lib/features/home/presentation/meal_preview_screen.dart` — takes `PreparedPhoto`, shows `Image.memory` (decoding a ≤1024 px JPEG for display is Flutter's own async image codec, not our UI-thread decode).
- `test/architecture_test.dart`:
  - replace "nothing in lib imports package:image yet" with **"only photo_prep_worker.dart imports package:image"** (expect exactly `['lib/features/capture/data/photo_prep_worker.dart']`) and **"preparePhotoSync is called only inside runKillable in photo_prep_service.dart"** (the only file mentioning `preparePhotoSync(` besides its definition is the service, and that line contains `runKillable(`);
  - replace "picker_service.dart passes no maxWidth…" with "picker passes exactly kPickerMaxEdge / kPickerQuality" (asserts the constants are used and equal 2048 / 92).
- `test/helpers/fakes.dart` — `FakePhotoPrepService` (returns a fixed tiny JPEG); add to `pumpApp`/`pumpScreen` overrides.

### l10n keys (en)
`capturePreparing` "Preparing photo…", `captureUnreadable` "This photo couldn't be read. Try another one.", `captureTooLarge` "This photo is too large to scan. Try another one.", `mealPhotoSize` "{kb} KB, {width}×{height}" (preview only; removed in SNC-07a).

### Tests
`test/features/capture/data/photo_prep_worker_test.dart` (pure, no isolate): 4000×3000 input ⇒ long edge 1024, aspect kept ±1 px; 800×600 input not upscaled; EXIF orientation 6 input ⇒ output width/height swapped and no orientation tag; input with EXIF GPS + ICC ⇒ output has **no APP1 `Exif\0\0` marker and no APP2 ICC marker** (scan bytes); noisy 1024² input forces quality fallback and stays ≤ 1 MiB; garbage bytes ⇒ `unreadable`. `test/features/capture/data/photo_prep_service_test.dart`: runs through the real `runKillable`, deletes the source file, cancel ⇒ `CancelledException`. `test/core/platform/picker_service_test.dart`: the fake platform receives maxWidth/ maxHeight 2048 and quality 92. `test/features/home/home_screen_test.dart`: pick → preview shows; prep failure ⇒ SnackBar, stays on Home.

### Acceptance
Camera and gallery both reach the preview; prepared JPEG ≤ 1 MiB, long edge ≤ 1024, no EXIF/GPS (test); merged manifest still has no `READ_MEDIA_*`/storage (existing CI check); no `package:image` outside the worker.

### Risks
- `imageQuality`/`maxWidth` on the Photo Picker path for a **very large PNG/HEIC** still costs native memory; acceptable (Android's `BitmapFactory` subsamples).
- `package:image` 4.x `bakeOrientation` + EXIF API names must be checked against the locked version (4.13.x); if `iccProfile`/`textData` differ, the strip test is what proves the fix.

---

## Phase SNC-07a — estimate domain, fake estimator, scan flow

**Closes:** SNC-07a. **Ships alone:** in debug builds the preview becomes a result screen fed by `FakeMealEstimator`; in release builds (no proxy yet) the screen says estimates aren't available in this build. A scan is counted only on success.

### Domain (all pure Dart, `lib/features/estimate/domain/`)
- `nutrient_range.dart` ```dart class NutrientRange { final double low; final double high; // invariant 0 <= low <= high const NutrientRange(this.low, this.high); factory NutrientRange.ordered(num a, num b);           // swaps, clamps < 0 to 0 double get mid => (low + high) / 2; NutrientRange widened({double minHalfWidth = kMinRelativeHalfWidth}); NutrientRange scaled(double factor); NutrientRange roundedOutward(double step);              // low floor, high ceil to step NutrientRange operator +(NutrientRange other); } const kMinRelativeHalfWidth = 0.20; ``` **The widening rule, exactly:** let `m = (low + high) / 2`. If `m == 0` the range is `[0, 0]`. Otherwise if `(high − low) / 2 < 0.20 × m`, the range becomes `[0.8 m, 1.2 m]`; else it is unchanged. Widening happens **before** rounding; rounding is always outward, so the ±20% guarantee survives it. Rounding steps: kcal 10, grams 5, macros 1. Sums of widened ranges are not re-widened (half-widths and midpoints add, so ±20% holds). Examples for the test table: `[500,500]`→`[400,600]`; `[480,520]`→`[400,600]`; `[400,600]` unchanged; `[300,900]` unchanged; `[0,0]` unchanged; `[0,10]` unchanged (half-width 5 ≥ 0.2×5); `[600,500]` ordered then widened → `[440,660]`; `[-5,10]` → `[0,10]`.
- `meal_estimate.dart` — `enum EstimateConfidence { low, medium, high }`; `class EstimatedItem { String name; NutrientRange grams, kcal, protein, carbs, fat; double portion /* 1.0 */; EstimatedItem copyWith(...); }`; `class MealEstimate { List<EstimatedItem> items; EstimateConfidence confidence; NutrientTotals get totals; }` where `NutrientTotals { kcal, protein, carbs, fat }` is the sum of item ranges (one authority, §1.2). JSON `toJson`/`fromJson` for the log (SNC-09).
- `estimate_parser.dart` — `EstimateOutcome parseEstimateResponse(String body)`; `sealed class EstimateOutcome` = `EstimateSuccess(MealEstimate)` | `EstimateNotFood`. Accepts only the wire format of `contract/estimate/README.md`; any deviation throws `EstimateFailure(EstimateFailureKind.server)`. Applies `NutrientRange.ordered` → `widened` → `roundedOutward` to every range. Trims names, caps at 80 chars, drops items with an empty name; zero items left ⇒ `EstimateNotFood`.
- `estimate_failure.dart` — `enum EstimateFailureKind { network, timeout, notFood, quota, server, unavailable }`; `class EstimateFailure implements Exception { kind }`. `notFood` covers "model says not food" and "photo blocked / unrecognised".
- `meal_estimator.dart` — `abstract interface class MealEstimator { Future<MealEstimate> estimate(PreparedPhoto photo, {required String locale, CancelToken? cancel}); }` — throws `EstimateFailure` (including `notFood`) on anything but success.

### Wire contract (new `contract/estimate/`)
`README.md` defines, and fixtures `ok_pho.json`, `ok_rice_plate.json`, `not_food.json`, `error_quota.json`, `error_timeout.json`, `bad_missing_kcal.json`, `bad_negative.json` exemplify:
- Request: `POST {base}/api/estimate?locale=vi`, `Content-Type: image/jpeg`, body = JPEG bytes (≤ 1,048,576), header `X-SnapCal-Client: android/{appVersion}`.
- 200 success: `{"v":1,"status":"ok","confidence":"medium","items":[{"name":"Phở bò", "grams":[350,450],"kcal":[420,560],"protein":[25,35],"carbs":[50,65],"fat":[10,18]}]}` (pairs are `[low, high]` numbers; `items` 1–12).
- 200 not food: `{"v":1,"status":"not_food"}`.
- Errors: non-2xx with `{"error":{"code":"<code>"}}`; codes and HTTP status: `bad_request` 400, `payload_too_large` 413, `unsupported_media_type` 415, `unrecognised` 422, `quota_exceeded` 429 (Phase 3), `upstream_error` 502, `bad_model_output` 502, `disabled` 503, `upstream_busy` 503, `upstream_timeout` 504, `misconfigured` 500.
- App mapping (in `HttpMealEstimator`, SNC-07c): 422 / `not_food` ⇒ notFood; 429 ⇒ quota; 504 ⇒ timeout; everything else non-2xx or unparsable ⇒ server.

### Data and presentation
- `lib/features/estimate/data/fake_meal_estimator.dart` — `FakeMealEstimator` returns a canned two-item Vietnamese meal after 800 ms; `FakeMealEstimator.failing(kind)` for manual error testing. It parses the fixture text `ok_pho.json` (inlined as a const string; a test asserts it equals the file) so the fake exercises the real parser.
- `lib/features/estimate/data/unavailable_meal_estimator.dart` — always throws `unavailable`.
- `lib/features/estimate/presentation/estimate_providers.dart` — `mealEstimatorProvider`: `kDebugMode ? FakeMealEstimator() : UnavailableMealEstimator()` (SNC-07c adds the HTTP branch).
- `lib/features/estimate/presentation/estimate_controller.dart` — `class EstimateController extends AutoDisposeFamilyNotifier<EstimateState, PreparedPhoto>` with `EstimateState = loading | success(MealEstimate) | failure(EstimateFailureKind)`. `Future<void> run()`:
  1. `scanId` = random 128-bit hex (`Random.secure`), one per controller instance (retries of the same photo reuse it);
  2. `if (!scanCounter.canScan(scanId))` ⇒ open paywall `PaywallSource.scanLimit`, state failure(quota);
  3. `await estimator.estimate(photo, locale: …, cancel: token)`;
  4. on success **only**: `scanCounter.tryConsume(scanId)` then `await whenPersisted()`;
  5. failures leave the counter untouched. Cancel on dispose. `ScanCounterController` doc comment changes from "counted when a scan is started" to "counted after a successful estimate"; its logic does not change.
- `lib/features/estimate/presentation/meal_result_screen.dart` (replaces `meal_preview_screen.dart`, which is deleted; route `/meal` builds it) — photo, loading state with Cancel, failure with message + Retry, success: "Estimate" chip, total kcal range, item names with kcal ranges, the disclaimer line. Read-only (editing is SNC-08).
- `lib/features/estimate/presentation/range_format.dart` — `RangeFormatter(l, locale)`: `String kcal(NutrientRange r)` ⇒ `l.kcalRange(lo, hi)` with `NumberFormat.decimalPattern`; `String grams(NutrientRange r)`; `[0,0]` ⇒ `l.gramsZero`. (Hide-numbers param in SNC-10.)
- `lib/features/estimate/presentation/estimate_error_text.dart` — `String estimateErrorText(AppLocalizations l, EstimateFailureKind k)`.

### l10n keys (en)
`estimateLabel` "Estimate", `kcalRange` "{low}–{high} kcal", `gramsRange` "{low}–{high} g", `gramsZero` "0 g", `estimateLoading` "Estimating your meal…", `estimateCancel` "Cancel", `estimateErrorNetwork` "No connection. Check your internet and try again.", `estimateErrorTimeout` "This is taking too long. Try again.", `estimateErrorNotFood` "We couldn't recognise food in this photo. Try a clearer photo of your meal.", `estimateErrorQuota` "You've used today's free scans.", `estimateErrorServer` "Something went wrong on our side. Try again in a moment.", `estimateErrorUnavailable` "Estimates aren't available in this build.", `disclaimerShort` "Estimates only. Not medical advice." Remove `mealComingSoon*`, `mealPhotoSize`.

### Tests
`test/features/estimate/domain/nutrient_range_test.dart` (the table above, plus scaled, `+`, rounding steps); `estimate_parser_test.dart` reads **every file in `contract/estimate/`** and checks the expected outcome (ok ⇒ items, widened; not_food; bad_* ⇒ `server`); `meal_estimate_test.dart` (totals = sum; JSON round-trip); `test/features/estimate/presentation/estimate_controller_test.dart`: success consumes one scan; each failure kind consumes none; retry after failure then success consumes one; Pro consumes none; no scans left ⇒ paywall, estimator not called; widget test `meal_result_screen_test.dart`: "Estimate" label and a "–" range are present, error + Retry shown per kind.

### Acceptance
Items + kcal range + macro ranges displayed from the fake; network / not-food messages clear; parser unit-tested against the shared fixtures; scan counted only on success.

### Risks
- A user can retry not-food photos for free forever; acceptable locally (costs money only once SNC-07c is live, and Phase 3 counts every proxy call server-side).
- Release builds between SNC-07a and SNC-07c show "not available": fine, no release is planned before Phase 4.

---

## Phase SNC-07b — `backend/` Vercel Function `POST /api/estimate`

**Closes:** SNC-07b. **Ships alone:** deployable proxy, tested with an injected `fetch`; the app does not call it yet. **Merge needs An:** new dev dependencies (D6) and the `.github` workflow. The swarm does not deploy; An sets env vars and deploys.

### Decision: raw JPEG body, plain `fetch`, no runtime dependency
- Body = raw `image/jpeg`, locale in `?locale=`. *Rejected:* multipart (needs a parser dependency or a hand-written one; boundary handling is a bug farm), base64 JSON (+33% bytes, double memory on both ends).
- Gemini through REST `fetch` (Node 24 built-in). *Rejected:* `@google/genai` — a runtime dependency for one POST; SDK upgrades become our upgrades.
- Tests compile with `tsc` to `.test-dist/` and run `node --test`. *Rejected:* running `.ts` directly with Node type-stripping — it needs `.ts` import specifiers, and Vercel's own TypeScript build of such imports is unproven; `.js` specifiers (nodenext style) work in both.
- Dev dependencies proposed (D6): `typescript` (~5.9), `@types/node` (24.x). Nothing else.

### Files (all new)
- `backend/package.json` — `"type": "module"`, `"private": true`, `"engines": {"node": "24.x"}`, scripts `lint` = `tsc --noEmit -p tsconfig.json`, `test` = `tsc -p tsconfig.test.json && node --test .test-dist/test/`, `check` = both. `backend/package-lock.json` committed.
- `backend/tsconfig.json` — `strict`, `module`/`moduleResolution` `nodenext`, `target es2023`, `noUncheckedIndexedAccess`, `verbatimModuleSyntax`, includes `api`, `src`. `backend/tsconfig.test.json` extends it, adds `test`, `outDir .test-dist`, `noEmit false`.
- `backend/vercel.json` — `{"regions":["sin1"],"functions":{"api/estimate.ts":{"maxDuration":60}}}`.
- `backend/.gitignore` — `node_modules/`, `.test-dist/`, `.vercel/`, `.env*`.
- `backend/README.md` — env vars, deploy steps for An, the "never log" rule, curl example.
- `backend/api/estimate.ts` — only `export const POST = createEstimateHandler(defaultDeps());` (Vercel answers 405 for methods not exported).
- `backend/src/config.ts` — `readConfig(env): Config | ConfigError`: `GEMINI_API_KEY` (required), `GEMINI_MODEL` (required; no default in code, so the model is only in env), `ESTIMATE_ENABLED` (must be `"1"`, else 503 `disabled` — fail closed: a fresh deploy costs nothing until An switches it on), `GEMINI_TIMEOUT_MS` (default 45000).
- `backend/src/body.ts` — `readCappedBody(request, maxBytes = 1_048_576): Promise<Uint8Array>` reads the stream and aborts as soon as the cap is passed (does not trust `Content-Length`); `isJpeg(bytes)` = starts with `FF D8 FF`.
- `backend/src/prompt.ts` — `buildPrompt(locale)`: estimate each distinct food item, grams and kcal and macros as low/high ranges, include cooking oil and sauces, item names in the locale's language, `is_food:false` and empty items if there is no food, no advice text. `SUPPORTED_LOCALES = ['en','vi','id','es','pt']`, unknown ⇒ `en`.
- `backend/src/schema.ts` — `MODEL_RESPONSE_SCHEMA` (JSON Schema): object with `is_food` boolean, `confidence` enum low/medium/high, `items` array `maxItems 12` of objects with `name` string and `grams_low, grams_high, kcal_low, kcal_high, protein_low, protein_high, carbs_low, carbs_high, fat_low, fat_high` numbers `minimum 0`; all required. (Gemini strips `maxLength` etc., so bounds are re-checked in code.)
- `backend/src/gemini.ts` — `buildGeminiRequest(image, locale)` and `callGemini(deps, cfg, image, locale): Promise<GeminiResult>`: `POST https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(cfg.model)}:generateContent`, headers `x-goog-api-key`, `content-type: application/json`; body `contents:[{role:"user",parts:[{text: prompt},{inlineData:{mimeType:"image/jpeg",data: base64}}]}]`, `generationConfig:{responseMimeType:"application/json", responseJsonSchema: MODEL_RESPONSE_SCHEMA, thinkingConfig:{thinkingLevel:"low"}, maxOutputTokens: 4096}`. Temperature left at the model default (Google's Gemini 3 guidance). `AbortController` with `cfg.timeoutMs`. Reads `candidates[0].content.parts[*].text` skipping `thought: true` parts; returns `usageMetadata` token counts. Mapping: abort ⇒ `upstream_timeout`; Gemini 429 ⇒ `upstream_busy`; other non-2xx ⇒ `upstream_error`; `promptFeedback.blockReason` or `finishReason` in a safety/prohibited set ⇒ `unrecognised`; `finishReason` other than `STOP` (e.g. `MAX_TOKENS`) or unparsable JSON ⇒ `bad_model_output`. Google's docs also show a newer `generationConfig.responseFormat.text` form; the request is built in this one function so a switch is a one-file change.
- `backend/src/validate.ts` — `validateModelOutput(json): Wire | {code:'bad_model_output'}`: types as schema; numbers finite; per-item bounds grams ≤ 3000, kcal ≤ 5000, each macro ≤ 500; names trimmed, control characters removed, 1–80 chars; `is_food:false` or zero items ⇒ `{"v":1,"status":"not_food"}`; else converts to the wire pairs. Does **not** reorder or widen (app authority, §1.2).
- `backend/src/errors.ts` — `errorResponse(code)` with the status table from the contract; responses carry `cache-control: no-store`.
- `backend/src/handler.ts` — `createEstimateHandler(deps: {fetch, env, log, now, authorize})`. Order: config ⇒ `authorize(request)` ⇒ content-type `image/jpeg` ⇒ capped body ⇒ magic bytes ⇒ Gemini ⇒ validate ⇒ JSON. `authorize` is the **Phase 3 seam**: `type Authorize = (req: Request) => Promise<{ok:true, subject?: string} | {ok:false, code:'quota_exceeded'|'bad_request'}>`; Phase 1 passes `allowAll`.
- `backend/src/log.ts` — `logEvent({outcome, code?, ms, bytes, model, promptTokens, outputTokens, thoughtsTokens})` one JSON line via `console.log`. **Never** the image, base64, headers, query string, IP, item names or the model text. A test asserts the logged line for a full request contains none of: the base64 prefix, `x-goog-api-key`, the key value, an item name.

### Tests (`backend/test/`, `node:test` + `node:assert`)
`handler.test.ts` with a fake `fetch`: happy path ⇒ 200 wire equal to `contract/estimate/ok_pho.json`-shape; disabled ⇒ 503 and fetch never called; missing key ⇒ 500 `misconfigured`; `text/plain` ⇒ 415; 1,048,577 bytes ⇒ 413 and fetch never called; PNG bytes with jpeg type ⇒ 415; upstream abort ⇒ 504; upstream 429 ⇒ 503 `upstream_busy`; blockReason ⇒ 422; MAX_TOKENS ⇒ 502; locale `xx` ⇒ prompt in English; request URL uses `GEMINI_MODEL` from env and the key only in the header; the log line has no secret/image. `validate.test.ts`: table of good/bad model outputs (negative, NaN, 6,000 kcal, 13 items, empty name, `is_food:false`). `contract.test.ts`: every `ok_*` / `not_food` fixture in `../contract/estimate/` round-trips through the wire type guard.

### CI — new `.github/workflows/backend.yml`
Triggers on `pull_request` and `push` to `main` with `paths: ['backend/**', 'contract/**', '.github/workflows/backend.yml']`; `permissions: contents: read`; `concurrency` as in `ci.yml`; one job: `actions/checkout` (same SHA as `ci.yml`), `actions/setup-node` **pinned by full commit SHA** of its current release tag (the coder looks up the SHA; Dependabot already watches actions), `node-version: 24`, `cache: npm`, `cache-dependency-path: backend/package-lock.json`, then in `backend/`: `npm ci`, `npm run lint`, `npm test`. Also add `contract/**` nowhere in `ci.yml` `paths-ignore` (the Flutter parser test reads it).

### Acceptance
POST `/api/estimate` validates size and type, calls Gemini with structured output, checks the result, times out, stores and logs no image, returns the coded errors; tests and lint green in `backend.yml`.

### Risks
- **Open endpoint until Phase 3.** Anyone with the URL can spend An's Gemini money. Controls now: `ESTIMATE_ENABLED` fail-closed, URL only in An's local builds, and An sets a Google Cloud billing budget alert and (optionally) a Vercel Firewall rate-limit rule [manual]. No public build may ship before Phase 3 entitlement + quotas.
- Vercel **Hobby is non-commercial**; a paid app needs Pro (~20 USD/month). An's call.
- Vercel **Preview deployments are protected by default**, so a debug app pointed at a preview URL gets 401; use the production URL of `snapcal-proxy` in `--dart-define`.
- Gemini 3.1 Pro latency with `thinkingLevel: low` is unmeasured; 45 s timeout and 60 s `maxDuration` are guesses. Token counts in the log let An measure cost and latency.
- `gemini-3.1-pro-preview` is a preview ID and may be renamed or retired; that is why it lives only in env.

---

## Phase SNC-07c — app calls the proxy

**Closes:** SNC-07c, SNC-07 and the Phase 1 "AI estimate" line. **Ships alone:** a debug build with `--dart-define=SNAPCAL_PROXY_URL=https://…` estimates real photos.

### Files
- New `lib/features/estimate/data/http_meal_estimator.dart` — `class HttpMealEstimator implements MealEstimator { HttpMealEstimator(Uri base, {HttpClient Function()? clientFactory, Future<Map<String,String>> Function()? extraHeaders, Duration timeout = const Duration(seconds: 55)}) }`. `dart:io HttpClient` with `connectionTimeout 10 s`; whole call wrapped in `.timeout(timeout)`; `cancel` token calls `client.close(force: true)`. Reads the response capped at 64 KiB. Maps `SocketException`/`HandshakeException`/`HttpException` ⇒ network, `TimeoutException` ⇒ timeout, statuses per the contract, then `parseEstimateResponse`. No automatic retry (each retry costs money). `extraHeaders` is the Phase 3 seam (Play Integrity token, RevenueCat app user ID). Base URL must be `https`, else the constructor throws `ArgumentError` (Android blocks cleartext in release anyway).
- `lib/features/estimate/presentation/estimate_providers.dart` — `const kProxyUrl = String.fromEnvironment('SNAPCAL_PROXY_URL');` provider: non-empty ⇒ `HttpMealEstimator(Uri.parse(kProxyUrl))`; empty ⇒ debug Fake / release Unavailable (as SNC-07a). The URL is never written in source.
- `android/app/src/main/AndroidManifest.xml` — add `<uses-permission android:name="android.permission.INTERNET" />` (our own code needs it now; relying on RevenueCat's merge would break if that plugin changes).
- `test/architecture_test.dart` — "the manifest asks for no network…" now **requires** INTERNET (rename the test); merged allow-list `mustHave` adds INTERNET; "lib has no HTTP client" becomes "only http_meal_estimator.dart uses HttpClient/Socket" (expect exactly that file); new test "no source file under lib/ contains `https://` followed by `vercel.app` and no `String.fromEnvironment('SNAPCAL_PROXY_URL', defaultValue:`".
- `lib/features/home/presentation/home_screen.dart` `_PhotoSourceSheet` — a one-line notice under the two options: `photoUploadNotice`.
- `docs/store/data_safety.md` — choose **Variant A**, delete Variant B: Photos collected, not shared (Google acts as service provider on the paid tier), processed ephemerally (proxy stores nothing; Gemini paid-tier retention to be re-checked by An), purpose App functionality, required for scanning; the estimate result is returned, not stored on the server; marketing must not say "photos never leave your phone". Health/fitness row: "not collected — estimates are only returned to the device and stored there" with a TODO for An to confirm against Play's definitions.
- `assets/legal/privacy_policy.md` — paragraph: meal photo sent over HTTPS to our server (Vercel, Singapore region) and Google Gemini to produce the estimate; not stored by us; meal log stays on the device.
- `README` / `backend/README.md` — how to build: `flutter run --dart-define=SNAPCAL_PROXY_URL=…`.

### l10n keys (en)
`photoUploadNotice` "Your photo is sent to our server and Google Gemini to estimate the meal. It isn't stored."

### Tests
`test/features/estimate/data/http_meal_estimator_test.dart` against a local `HttpServer.bind(InternetAddress.loopbackIPv4, 0)` over plain http, reached through the named constructor `@visibleForTesting HttpMealEstimator.forTest(Uri base)` (from `package:flutter/foundation.dart`), which skips only the https check; the public constructor still refuses http. Cases: sends `Content-Type: image/jpeg`, body bytes and `?locale=`; each contract fixture and status maps to the right outcome/kind; server that never answers ⇒ timeout; refused port ⇒ network; 1 MB garbage response ⇒ server (cap); cancel aborts. Provider test: empty define ⇒ Fake in debug.

### Acceptance
Real photo → proxy → estimate on device (An, SNC-13); errors as in SNC-07a; Data Safety sheet and privacy draft say the photo is sent and not stored; no URL or key in the repo.

### Risks
- Test-only http path is a hole if misused; it is a named constructor only reachable from tests (`@visibleForTesting`) and an architecture test asserts no `lib/` file calls it.
- The Data Safety "Shared: No / ephemeral" answers depend on Google's paid-tier terms; An re-checks before submission.

---

## Phase SNC-08 — result screen with editing

**Closes:** SNC-08 and Phase 1 line "Result screen". **Ships alone:** the user corrects portions and items and sees totals change; nothing is saved yet.

### Domain — `lib/features/estimate/domain/portion.dart`
- `enum PortionSize { small, regular, large }` with factors `0.75 / 1.0 / 1.25` (*rejected:* free slider — imprecise on a phone and invites "eat less" fiddling).
- `EstimatedItem scaleItem(EstimatedItem base, double factor)` — every range of the **original** item `scaled(factor)` then `roundedOutward`, `portion = factor`; always from the original, never compounding. `factor` clamped to `[0.1, 5.0]`.
- `double factorForGrams(EstimatedItem base, double grams) = grams / base.grams.mid` (custom grams input); `base.grams.mid == 0` ⇒ factor 1.
- `MealEstimate renameItem(est, i, name)`, `removeItem(est, i)` (removing the last item is not allowed: the button is disabled).

### Presentation
- `lib/features/estimate/presentation/meal_edit_controller.dart` — `MealEditController` holds `original` and `edited` `MealEstimate`; methods `setPortion(i, PortionSize)`, `setGrams(i, double)`, `rename(i, String)`, `remove(i)`, `resetAll()`. Totals always from `MealEstimate.totals`.
- `meal_result_screen.dart` — success state: total card (kcal range large, "Estimate" chip, macros row P/C/F ranges, confidence text when low), item list with S/M/L `SegmentedButton`, "grams" field (dialog), rename (dialog), remove; `MedicalDisclaimer` at the bottom.
- New `lib/core/widgets/medical_disclaimer.dart` — `MedicalDisclaimer({bool long = false})` using `disclaimerShort` / `disclaimerLong`; reused by onboarding and Settings.
- **"Report this result" is not in SNC-08.** It needs a backend endpoint (the URL opener only opens https, so `mailto:` would need a channel change); see Phase 3.
- Neutral colours: totals use `colorScheme.primary`/`onSurface`; no error colour.

### l10n keys (en)
`portionSmall` "Small", `portionRegular` "Regular", `portionLarge` "Large", `portionGrams` "Set grams", `portionGramsHint` "Grams for this item", `itemRename` "Rename", `itemRemove` "Remove", `estimateTotal` "Total (estimate)", `macroProtein` "Protein", `macroCarbs` "Carbs", `macroFat` "Fat", `confidenceLow` "Hard to tell from this photo, so the range is wide.", `disclaimerLong` "SnapCal shows estimates from a photo. They can be wrong. SnapCal is not medical advice and does not diagnose or treat any condition. Talk to a health professional for advice about your diet.", `editReset` "Undo changes".

### Tests
`test/features/estimate/domain/portion_test.dart`: S/M/L on `[400,600]` kcal ⇒ `[300,450]`, `[400,600]`, `[500,750]`; S then L equals L from original (no compounding); grams 200 on an item with grams `[150,250]` ⇒ factor 1.0; clamp bounds; ranges stay ≥ ±20% after scaling; totals after remove. Widget test `meal_result_screen_test.dart`: shows "Estimate" label, "450–600 kcal" style range, disclaimer; tapping Large updates the total. `test/responsible_design_test.dart` (§1.5) added.

### Acceptance
Range + macros + estimate label + disclaimer on screen; portion maths unit-tested.

### Risks
Scaling a wide range by 1.25 makes it look more precise in grams than it is; accepted, ranges remain ranges.

---

## Phase SNC-09 — meal log on the device

**Closes:** SNC-09 and Phase 1 line "Meal log". **Ships alone:** "Save to log" on the result screen; Home lists today's meals with edit (rename / portion) and delete.

### Decision: one JSON file per month in the app support directory
`getApplicationSupportDirectory()/meal_log/2026-12.json`, written atomically (`.tmp` + `rename`). Volume: ~5 meals/day × ~500 bytes ≈ 75 KB per month file, ≈ 0.9 MB a year; Today and the week only read one or two month files.
- *Rejected: SharedPreferences JSON* — Android rewrites the whole prefs XML on every write and loads it all at startup; the log would grow inside the same file as settings and break the "prefs only for settings" pattern.
- *Rejected: one file for all time* — decoding years of log on every start.
- *Rejected: sqflite / drift* — new dependency; not needed for append + per-day reads.
- *Not stored:* the photo. Privacy and storage stay simple; history shows names and ranges.

### Files
- `lib/features/meal_log/domain/meal_entry.dart` — `class MealEntry { String id; DateTime eatenAt /* UTC */; String dateKey /* localDateKey at save */; MealEstimate meal; DateTime updatedAt; }` JSON with the estimate's `toJson`.
- `lib/features/meal_log/domain/meal_log_file.dart` — `const kMealLogSchemaVersion = 1;` `MealLogDecode decodeMonth(String raw)` ⇒ `ok(List<MealEntry>)` | `newerVersion` | `corrupt`; `String encodeMonth(List<MealEntry>)` ⇒ `{"v":1,"meals":[…]}`. Unknown fields are ignored; entries that fail to parse are dropped individually.
- `lib/features/meal_log/data/meal_log_store.dart` — `MealLogStore(Directory root)`: `Future<List<MealEntry>> month(String yyyyMm)`, `Future<void> upsert(MealEntry)`, `Future<void> delete(String id, String yyyyMm)`. All writes go through one serial `Future` queue (same pattern as `PaywallStatsNotifier.set`). `newerVersion` ⇒ the store becomes read-only for that month (never overwrite data a newer app wrote). `corrupt` ⇒ rename to `2026-12.corrupt-<epochMs>.json`, start empty. Decoding a month file runs on the main isolate (≤ 100 KB, < 5 ms); move to `Isolate.run` only if a month exceeds 512 KB.
- `lib/features/meal_log/presentation/meal_log_controller.dart` — `AsyncNotifier<List<MealEntry>>` for today (`mealLogTodayProvider`), `save(MealEstimate)`, `update(MealEntry)`, `delete(id)`; `mealLogStoreProvider` overridden in `main.dart` after `getApplicationSupportDirectory()` (like `sharedPreferencesProvider`).
- `meal_result_screen.dart` — "Save to log" button; after save, back to Home with SnackBar. Opening an existing entry from Home reuses `MealResultScreen` in edit mode (route `/meal/entry/:id`), with "Save changes" and "Delete" (confirm dialog).
- `lib/features/home/presentation/home_screen.dart` — Today list of entries (name of the first two items + "+N", kcal range).
- `test/helpers/fakes.dart` — `mealLogStoreProvider` override with a temp directory.

### l10n keys (en)
`logSave` "Save to log", `logSaved` "Saved to your log", `logSaveChanges` "Save changes", `logDelete` "Delete", `logDeleteConfirmTitle` "Delete this meal?", `logDeleteConfirmBody` "This removes it from your log.", `logMoreItems` "+{count} more", `logSaveFailed` "Couldn't save. Try again."

### Tests
`test/features/meal_log/domain/meal_log_file_test.dart` (round-trip; `v:2` ⇒ newerVersion; garbage ⇒ corrupt; one bad entry dropped, others kept); `test/features/meal_log/data/meal_log_store_test.dart` with `Directory.systemTemp`: add/edit/delete persist across a new store instance; 20 concurrent upserts all present; corrupt file renamed; newer-version file untouched after an attempted write; a meal saved at 23:59 local stays in that day (`dateKey`). Widget: save → appears on Home; delete with confirm.

### Acceptance
Add / edit / delete on device, persisted across restarts, with tests.

### Risks
Clearing app data deletes the log (no backup: `allowBackup="false"`); stated in privacy draft. Time-zone travel: entries keep their saved `dateKey`.

---

## Phase SNC-10 — daily summary and hide-numbers mode

**Closes:** SNC-10 and Phase 1 line "Daily summary".

### Files
- `lib/features/summary/domain/daily_summary.dart` — `class DailySummary { int mealCount; NutrientTotals totals; }`; `DailySummary summarise(Iterable<MealEntry> entries, String dateKey)` filters by `dateKey`, sums with `NutrientRange +`.
- `lib/features/summary/presentation/today_card.dart` — "Today (estimate)", kcal range, P/C/F ranges, meal count; when a target is set (SNC-11 adds it; card hides the line until then) shows "Your target: 2,000 kcal" as plain text. **No** "left"/"over" number, no progress bar, no colour change when the range passes the target.
- `lib/core/prefs.dart` — key `kHideNumbersKey = 'hide_numbers'`, `AppPrefs.hideNumbers` / `setHideNumbers`, `HideNumbersNotifier` + `hideNumbersProvider` (copy of the `PaywallStatsNotifier` pattern, default OFF).
- `range_format.dart` — `RangeFormatter` takes `hidden`; when true every method returns `null` and callers render nothing (one authority, enforced by §1.5 test). Result screen, Today card and log list all read `hideNumbersProvider` once and pass it in.
- `lib/features/pro/presentation/settings_screen.dart` — new section "Your log" with `SwitchListTile` "Hide calorie numbers".
- `lib/features/home/presentation/home_screen.dart` — Today card replaces the static "No meals yet" card.

### l10n keys (en)
`summaryTodayTitle` "Today (estimate)", `summaryMeals` "{count, plural, =0{No meals yet} =1{1 meal} other{{count} meals}}", `summaryTarget` "Your target: {kcal} kcal", `settingsLogSection` "Your log", `settingsHideNumbersTitle` "Hide calorie numbers", `settingsHideNumbersSubtitle` "Show your meals without calories or macros."

### Tests
`test/features/summary/domain/daily_summary_test.dart` (empty day; three meals sum exactly; other dates excluded; result keeps ±20%); `test/core/prefs_test.dart` hide numbers default OFF + write failure rollback; widget tests: hidden mode shows no digit followed by "kcal" on Home, result screen and log (regex `\d\s*kcal` not found); target above or below the range renders the same neutral style (golden-free: compare `TextStyle.color` equals `onSurface`).

### Acceptance
Sum of ranges + macros for today on Home; neutral wording and colours; hide-numbers works on every screen that shows numbers.

### Risks
A new screen added later that bypasses `RangeFormatter` would leak numbers in hidden mode; the §1.5 test catches direct `kcalRange(` use but not raw `toString()` — reviewers check.

---

## Phase SNC-11 — onboarding, target, help resources

**Closes:** SNC-11 and Phase 1 line "Onboarding".

### Domain — `lib/features/onboarding/domain/target_rules.dart`
```dart
const kMinSuggestedTargetKcal = 1200;   // never suggest below this
const kTargetInputMin = 500, kTargetInputMax = 10000;
const kTargetPresets = [1600, 1800, 2000, 2200, 2500];
enum TargetCheck { none, invalid, outOfRange, needsConfirmation, ok }
TargetCheck checkTarget(String input);   // '' ⇒ none; non-integer ⇒ invalid;
// <500 or >10000 ⇒ outOfRange; 500..1199 ⇒ needsConfirmation; else ok
```
Locale digits/grouping: strip spaces, `.` and `,` before parsing. The bounds 500–10,000 are input sanity limits, not advice (*rejected:* a hard 1,200 floor — AGENTS.md says caution + confirm, not forbid).
- `lib/features/onboarding/domain/help_resources.dart` — `const kHelpResourcesUrl = 'https://findahelpline.com';` (D7, An confirms).

### Prefs (`lib/core/prefs.dart`)
`kOnboardingVersionKey` (int; current `kOnboardingVersion = 1`), `kAgeGateKey` (`'adult' | 'under18'`), `kDailyTargetKey` (int, absent = none). Notifier `OnboardingNotifier` + `onboardingProvider` exposing `{ageGate, completedVersion, target}`.

### Flow and routing
- `lib/core/router.dart` — top-level `redirect`: read `onboardingProvider`; `ageGate == under18` ⇒ `/blocked`; `completedVersion < kOnboardingVersion` ⇒ `/onboarding`; never redirects away from `/privacy` (policy must stay readable).
- `lib/features/onboarding/presentation/onboarding_screen.dart` — three pages: (1) "Are you 18 or older?" Yes / No (*rejected:* birth-date entry — collects more data for no better assurance); No ⇒ store `under18`, go `/blocked`; (2) disclaimer (`MedicalDisclaimer(long: true)`) + photo-upload notice, "I understand"; (3) optional target: preset chips (all ≥ 1,200, asserted by test), custom field, "Skip". `needsConfirmation` ⇒ dialog `targetLowCautionTitle/Body` with "Use this target" / "Change it"; only "Use this target" saves.
- `lib/features/onboarding/presentation/blocked_screen.dart` — "SnapCal is for adults", no way forward (reinstall resets).
- `lib/features/onboarding/presentation/target_dialog.dart` — the same target editor used by Settings (one widget, one `checkTarget`).
- `settings_screen.dart` — "Your log" section gains "Daily target" (opens the dialog; "Remove target"), "Not medical advice" (`MedicalDisclaimer(long:true)` in a dialog), "Help and support resources" (`urlOpenerProvider.openUrl(kHelpResourcesUrl)`, failure SnackBar). `today_card.dart` now shows `summaryTarget`.

### l10n keys (en)
`onboardingAgeTitle` "Are you 18 or older?", `onboardingAgeBody` "SnapCal is made for adults.", `onboardingYes` "Yes, I'm 18 or older", `onboardingNo` "No", `blockedTitle` "SnapCal is for adults", `blockedBody` "Thanks for your interest. SnapCal is only for people aged 18 and over.", `onboardingDisclaimerTitle` "Before you start", `onboardingUnderstand` "I understand", `onboardingTargetTitle` "Daily target (optional)", `onboardingTargetBody` "You can set a daily calorie target, or skip this. You can change it any time in Settings.", `onboardingSkip` "Skip", `targetCustomHint` "Your own number (kcal)", `targetInvalid` "Enter a whole number.", `targetOutOfRange` "Enter a number between {min} and {max}.", `targetLowCautionTitle` "This target is very low", `targetLowCautionBody` "Targets under {min} kcal a day are below what is generally recommended for adults. Please talk to a health professional before using a target this low. Do you still want to use it?", `targetUseAnyway` "Use this target", `targetChange` "Change it", `targetRemove` "Remove target", `settingsTarget` "Daily target", `settingsTargetNone` "Not set", `settingsDisclaimer` "Not medical advice", `settingsHelpResources` "Help and support resources", `settingsHelpResourcesSubtitle` "If food or eating feels hard, support is available.", `settingsHelpOpenFailed` "Couldn't open the link."

### Tests
`test/features/onboarding/domain/target_rules_test.dart`: table `''`→none, `abc`→invalid, `499`→outOfRange, `500`→needsConfirmation, `1199`→needsConfirmation, `1200`→ok, `2,000`/`2.000`/`2 000`→ok, `10001`→outOfRange; every preset ≥ `kMinSuggestedTargetKcal`. Widget: under-18 path ends on blocked screen and survives restart (prefs); typing 1000 shows the caution, "Change it" saves nothing, "Use this target" saves 1000; Skip leaves no target; Settings help link calls `FakeUrlOpener` with `kHelpResourcesUrl`; router test: fresh install lands on onboarding, completed lands on Home.

### Acceptance
18+ gate, disclaimer, optional target never suggested below 1,200 kcal, low typed target needs caution + confirm (unit + widget tested), Settings link to help resources.

### Risks
Existing widget tests that `pumpApp` straight to Home will hit the onboarding redirect; `pumpApp` gets an `onboarded: true` default that seeds the prefs.

---

## Phase SNC-12 — translations (lead)

All non-en values that still equal the en value are translated for vi / id / es / pt (SNC-06..11 keys). Allow-list of keys that may stay identical: `appTitle`, `paywallTitle`, `gramsZero`. New test `test/l10n_translated_test.dart` enforces it. Responsible-design wording rules apply to every language (lead reviews vi; id/es/pt flagged for native-speaker review, `[manual]` in TASKS.md). `agy` is unavailable (account disabled), so the lead writes them and the swarm review replaces the `agy` review.

---

## Later phases (outline; each becomes its own planned PR set)

**Phase 2 — History and weekly charts** [swarm]. `lib/features/history/`: day list from the month files, a weekly bar chart drawn with `CustomPainter` (no chart dependency), bars show the range midpoint with a range whisker, neutral colours, no target line colour change, no streaks; respects hide-numbers (chart without axis numbers). No open decision.

**Phase 2 — Favourites / quick add** [swarm]. Store a `MealEstimate` as a favourite (`meal_log/favourites.json`, same file pattern); "Add again" creates a new entry without a scan (no AI cost, no counter). No open decision.

**Phase 2 — Manual entry + nutrition database search** [swarm]. Needs a data source: the brief proposes a bundled CC0 table (USDA FDC subset + curated VN/ID dishes). Which dishes and whether VN FCT permission is sought is an An decision (brief Q9); manual entry with user-typed ranges can ship first. Untagged "Export CSV" stays with the nightly task.

**Phase 3 — Paywall** [swarm]. Reuse the scaffold paywall; product set depends on **D2 (lifetime)**. PR stops for An.

**Phase 3 — Free daily limit and Pro fair use** [swarm]. App side keeps `ScanCounterController` as display + UX gate only; the server is the authority (app counters are trivially reset). Values are **D3**; Pro fair-use copy must be soft. Server counters need **D5** (store) — PR stops for An. Cost warning repeated.

**Phase 3 — Backend entitlement (RevenueCat)** [swarm]. Implement `authorize` in `backend/src/auth.ts`: app sends RevenueCat app user ID (`X-SnapCal-User`) via `extraHeaders`; proxy calls RevenueCat REST with `REVENUECAT_SECRET_KEY` (Vercel env, Sensitive, An adds) and caches 10 minutes (cache needs **D5**). Data Safety: proxy receives the RevenueCat ID (already declared). PR stops for An (secret).

**Phase 3 — Play Integrity** [swarm]. Standard request once per session/day; proxy verifies with Google, issues a short-lived HMAC token (`PROXY_TOKEN_SECRET` env). Needs a Google Cloud project link and possibly the `play_integrity` plugin (new dependency) or a small Kotlin channel method (preferred: no dependency). Quota increase request is `[manual]`. PR stops for An.

**Phase 3 — Quota counters + spend kill switch** [swarm]. Per user / install / IP daily counters and a global daily spend counter computed from logged token usage × price env; over **D4** ⇒ `disabled` 503 for everyone. Needs **D4** and **D5**. Also the optional `POST /api/report` ("report this result": reason enum + item names, no photo) if An wants it for Play's AI-content guidance. PR stops for An.

**Phase 4** [swarm]. Icon / adaptive icon / splash (replace FitPix art); signing config is already in Gradle — only placeholders and docs, An approves; R8 keep rules re-checked with the release AAB; privacy policy final (hosted URL is `[manual]`); Data Safety final (Variant A, re-check Gemini paid-tier retention and the health-info question); store listing + screenshot captions in 5 languages with the disclaimer and without "photos never leave your phone". Signing / secret PRs and anything touching **D1** stop for An.

---

## Verification

### Test per acceptance criterion

| Ticket | Acceptance criterion | Test (file › name) |
|---|---|---|
| SNC-06 | No READ_MEDIA_* / storage | `architecture_test.dart` › merged RELEASE manifest allow-list (existing) |
| SNC-06 | Photo ≤ 1 MiB, ≤ 1024 px | `photo_prep_worker_test.dart` › downscales 4000×3000 / quality fallback |
| SNC-06 | EXIF/GPS stripped, orientation baked | `photo_prep_worker_test.dart` › no APP1 Exif marker / orientation 6 |
| SNC-06 | Resize only in isolate | `architecture_test.dart` › only photo_prep_worker imports package:image; called inside runKillable |
| SNC-07a | Parser handles items + ranges | `estimate_parser_test.dart` › every contract fixture |
| SNC-07a | ±20% widening | `nutrient_range_test.dart` › widening table |
| SNC-07a | Scan counted only on success | `estimate_controller_test.dart` › success consumes one / failures consume none |
| SNC-07a | Clear error messages | `meal_result_screen_test.dart` › message per failure kind |
| SNC-07b | Size / type limits | `handler.test.ts` › 413 / 415 / magic bytes |
| SNC-07b | Structured output + validation | `handler.test.ts` › request body has responseJsonSchema; `validate.test.ts` table |
| SNC-07b | Timeout, clear errors | `handler.test.ts` › abort ⇒ 504, 429 ⇒ 503, block ⇒ 422 |
| SNC-07b | No image / key in logs | `handler.test.ts` › log line contains no base64, key or item name |
| SNC-07b | Model only from env | `handler.test.ts` › URL uses GEMINI_MODEL; missing ⇒ 500 |
| SNC-07c | Error mapping over HTTP | `http_meal_estimator_test.dart` › status/fixture table, timeout, network |
| SNC-07c | No hard-coded URL / one HTTP file | `architecture_test.dart` › only http_meal_estimator uses HttpClient; no vercel.app |
| SNC-07c | INTERNET declared | `architecture_test.dart` › manifest requires INTERNET |
| SNC-08 | Portion maths | `portion_test.dart` › S/M/L, no compounding, clamp |
| SNC-08 | Estimate label + range + disclaimer | `meal_result_screen_test.dart` › label, "–" range, disclaimer |
| SNC-08..11 | No shame words / red | `responsible_design_test.dart` |
| SNC-09 | Add / edit / delete persist | `meal_log_store_test.dart` › persists across instances |
| SNC-09 | Schema versioning safe | `meal_log_file_test.dart` › v2 newerVersion untouched; corrupt renamed |
| SNC-10 | Daily sum | `daily_summary_test.dart` |
| SNC-10 | Hide numbers everywhere | widget tests › no `\d\s*kcal` with hide on |
| SNC-11 | 1,200 rule and confirm flow | `target_rules_test.dart`; onboarding widget test › caution + confirm |
| SNC-11 | 18+ gate | onboarding widget test › under-18 blocked after restart |
| SNC-11 | Help link | settings widget test › opens kHelpResourcesUrl |
| SNC-12 | All new keys translated | `l10n_translated_test.dart` |

`backend.yml` and `ci.yml` must both be green on every PR that touches their paths.

### On-device check after each deploy (most easily missed first)
1. **Hide numbers ON**: open Home, a result, the log, Settings — no calorie digit anywhere (SNC-10 onward).
2. **A gallery HEIC photo** (Samsung/Pixel "high efficiency" setting) scans; and a photo taken in portrait is upright on the result screen.
3. Free scan count drops by one only after a successful result; airplane mode, then retry, does not drop it.
4. App info → Permissions shows Camera only (no Photos/Media, no Microphone); Camera is asked the first time "Take a photo" is used, not at start.
5. Typing a 1,000 kcal target shows the caution; "Change it" keeps the old value.
6. Under-18 "No" blocks the app after force-stop and relaunch.
7. Ranges read "450–600 kcal" with the "Estimate" label, in vi too (digit grouping).
8. Vercel runtime logs for a scan show one JSON line with token counts and no photo data.

## Risks (change-specific)

1. **Unprotected paid endpoint in Phase 1–2.** Every call costs ~0.01–0.03 USD and there is no entitlement or quota until Phase 3. Fail-closed `ESTIMATE_ENABLED`, URL only in An's builds, Google budget alert [manual]. No public track before Phase 3.
2. **Yearly plan economics** with Gemini 3.1 Pro (see §0); measured token logs from SNC-07b are the input to D2–D4.
3. **package:image metadata API**: if `exif`/`iccProfile`/`textData` resets are wrong, GPS could leave the phone inside the JPEG. The byte-scan test is the guard; it must use a real GPS-tagged fixture, not one generated by the same library call it tests.
4. **Onboarding redirect** changes the start route for every existing widget test and for An's installed debug build (it will show onboarding once).
5. **Contract drift**: Dart parser and TypeScript validator are two copies of one format; the shared `contract/estimate/` fixtures are the only thing keeping them aligned — a PR that changes one side without a fixture change is not clean.
6. **Preview model ID** may be retired without notice; env-only, but the app shows `server` errors until An updates `GEMINI_MODEL`.
7. **Corrupt-log rename** keeps the user's data but the app then shows an empty day; the file is recoverable only by hand. Acceptable for v1, noted in the PR.

---

## Amendments after review (round 1, 2026-12-20)

These override the phase text above where they differ.

1. **SNC-07b + SNC-07c: dev access token until Phase 3.** `backend/src/config.ts` also reads `PROXY_DEV_TOKEN` (required; missing ⇒ 500 `misconfigured`, fail closed). The Phase 1 `authorize` compares header `X-SnapCal-Dev-Token` with it in constant time (hash both with SHA-256 and `crypto.timingSafeEqual` the digests, so a length mismatch never throws); missing or wrong ⇒ 401 `unauthorized` (add the code to the contract table). Handler tests: no header, wrong header, right header. The app sends the token from `String.fromEnvironment('SNAPCAL_PROXY_TOKEN')` (An's local `--dart-define`, never committed). It is not a real secret (it ships inside An's debug APK), only a guard against a leaked URL; Phase 3 replaces it with entitlement + Play Integrity. Also cap the body before reading (already) and set `maxDuration` so one call cannot run long. *Superseded by the Play Integrity phase:* `PROXY_DEV_TOKEN` is needed, and accepted, only with `ALLOW_DEV_TOKEN=1` (see `backend/README.md`).
2. **SNC-07a: reserve, then release.** Use the existing `ScanCounterController` pattern. `tryConsume` does **not** check the limit (it only skips Pro and duplicate ids), so `EstimateController.run` calls `canScan(scanId)` and then `tryConsume(scanId)` in the same synchronous block, with no `await` between them (Dart is single-threaded, so two parallel scans cannot both pass at 1 left); `canScan` false ⇒ paywall, estimator not called. Then the estimate call; on any failure or cancel call `release(scanId)`. Net effect: only successful scans are counted. If the app process dies mid-call the reservation stays (accepted edge). Tests: success ⇒ 1; each failure ⇒ 0; two concurrent scans at 1 left ⇒ the second gets the paywall; Pro ⇒ 0.
3. **SNC-07a parser: rejected vs repaired.** Repaired: swapped pairs (`ordered`). Rejected (⇒ `server`): negative numbers, non-finite numbers, grams > 3000, kcal > 5000, a macro > 500 per item, more than 12 items, missing fields, wrong `v`. So `bad_negative.json` ⇒ `server`, and the app mirrors the proxy's bounds (`lib/features/estimate/domain/estimate_bounds.dart`, one file; backend `validate.ts` is the other copy, both tested against the same fixtures).
4. **SNC-07b tests/CI.** `node --test ".test-dist/test/*.test.js"` (glob, not a directory). Tests find fixtures from `process.cwd()` (`backend/`) as `../contract/estimate/`. Runtime code under `api/` and `src/` never imports `contract/` (it is outside the Vercel Root Directory).
5. **Logging (low, accepted).** The handler never logs a caught error's message or stack, only its code. Vercel's own platform logs record IP, path and query; `data_safety.md` and the privacy policy say so (SNC-07c).
6. **Prompt (low, accepted).** The prompt tells the model to treat any text visible in the photo as data, not instructions.
7. **Imports (low, accepted).** `meal_log` may import `estimate/domain`; `estimate/presentation` may import `meal_log` (save button). Domain folders never import presentation; no cycle between domain folders.
