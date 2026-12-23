# TASKS.md — SnapCal backlog

Rules: see `AGENTS.md`. `[swarm]` = owned by the Claude feature swarm (one PR per
phase, plan in `docs/pipeline/02-plan.md`); other agents skip these.
`[manual]` = An only. `[agy]` = dispatched to the Antigravity CLI by the Claude lead.
Untagged items are open to the nightly task.

**Current sprint: [docs/sprints/sprint-01.md](docs/sprints/sprint-01.md)** (tickets
`SNC-NN`, one PR per ticket). Items here are kept in sync with the sprint files.

## Phase 0 — setup

- [x] [swarm] Repo rules (`AGENTS.md`, `CLAUDE.md`, `TASKS.md`, roadmap, sprint-01, Data Safety draft) + brief `docs/pipeline/00-brief.md` (this PR)
- [x] [swarm] Flutter scaffold copied from FitPix core (theme, router, prefs, killable isolate) + pro feature (paywall, entitlement, free limits, RevenueCat) — PR #2
- [x] [swarm] CI: `dart format`, gen-l10n check, `flutter analyze`, `flutter test`, manifest allow-list, R8 release AAB — PR #2
- [ ] [manual] Decide applicationId (proposed `com.snapcallabs.snapcal`; permanent after first upload)

## Phase 1 — core

- [x] [swarm] Capture / import: in-app camera or Android Photo Picker; resize in an isolate
- [ ] [swarm] AI estimate: Gemini 3.1 Pro through our Vercel proxy in `backend/` (SNC-07a app domain, SNC-07b proxy, SNC-07c app client)
- [x] [swarm] Result screen: calorie range + macros with "estimate" label; edit portion size and items
- [x] [swarm] Meal log (local storage on the device)
- [x] [swarm] Daily summary (range totals, neutral wording, "hide numbers" mode)
- [ ] [swarm] Onboarding: age gate (18+), "not medical advice" disclaimer, optional target with the 1,200 kcal floor and low-target caution
- [ ] [manual] Create Vercel project `snapcal-proxy` (Root Directory `backend`, region `sin1`) + env `GEMINI_API_KEY` (Sensitive) and `GEMINI_MODEL`

## Phase 2 — advanced

- [ ] [swarm] History and weekly charts
- [ ] [swarm] Favourites / quick add
- [ ] [swarm] Manual entry + search in a nutrition database
- [ ] Export meal log as CSV (split 2026-12-23)
  - [x] CSV encoder in `lib/features/meal_log/domain/meal_log_csv.dart` (pure Dart: one row per item, low / high estimate pairs, RFC 4180 quoting, CSV-injection guard, UTF-8 BOM, date range) + unit tests
  - [ ] Export screen / button + share sheet or system file picker (no storage permission), translated column headers in en / vi / id / es / pt; after the Phase 2 swarm PRs (#17–#19) merge, since they touch `home_screen.dart`, `meal_log/**` and the ARB files. Needs An's choice of share mechanism (e.g. `share_plus`, a new dependency)

## Phase 3 — monetisation

- [ ] [swarm] Paywall (reused from FitPix), weekly / yearly 3-day trial / lifetime
- [ ] [swarm] Free scan limit per day
- [ ] [swarm] Pro fair-use cap on scans
- [ ] [swarm] Backend entitlement check before calling the AI (cloud option only)
- [ ] [manual] Decide the lifetime plan (keep, drop or cap — per-scan AI cost)
- [ ] [manual] Create RevenueCat project, Play products (weekly, yearly 3-day trial, lifetime), API key

## Phase 4 — Play Store readiness

- [ ] [swarm] Icon, adaptive icon, splash
- [ ] [swarm] Signing config + R8 rules
- [ ] [swarm] Privacy policy
- [ ] [swarm] Data Safety sheet final (`docs/store/data_safety.md`, pick the variant)
- [ ] [swarm] Store listing + screenshot captions in en / vi / id / es / pt (with disclaimer)
- [ ] [manual] Create upload keystore and `key.properties` (never committed)
- [ ] [manual] Play Console health apps declaration
- [ ] [manual] Native-speaker review of vi / id / es / pt strings
