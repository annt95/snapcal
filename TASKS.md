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
- [x] [manual] Decide applicationId: `com.anngolabs.snapcal` (An, 2026-12-23, replaces the earlier choice; permanent after first upload)

## Phase 1 — core

- [x] [swarm] Capture / import: in-app camera or Android Photo Picker; resize in an isolate
- [x] [swarm] AI estimate: Gemini 3.1 Pro through our Vercel proxy in `backend/` (SNC-07a app domain, SNC-07b proxy, SNC-07c app client)
- [x] [swarm] Result screen: calorie range + macros with "estimate" label; edit portion size and items
- [x] [swarm] Meal log (local storage on the device)
- [x] [swarm] Daily summary (range totals, neutral wording, "hide numbers" mode)
- [x] [swarm] Onboarding: age gate (18+), "not medical advice" disclaimer, optional target with the 1,200 kcal floor and low-target caution
- [ ] [manual] Create Vercel project `snapcal-proxy` (Root Directory `backend`, region `sin1`) + env `GEMINI_API_KEY` (Sensitive) and `GEMINI_MODEL`

## Phase 2 — advanced

- [x] [swarm] History and weekly charts (PR #17)
- [x] [swarm] Favourites / quick add (PR #18)
- [x] [swarm] Manual entry (PR #19)
- [x] [swarm] Food search, PR 1 of 4: USDA FNDDS table, build tool, search screen, sources text (plan `docs/pipeline/03-food-search-plan.md`; data sources chosen by An on 2026-12-23)
- [x] [swarm] Food search, PR 2 of 4: TACO table and food names in vi / id / es / pt; restore "Common foods also have a name in your language" in `foodSearchLanguageNote`
- [x] [swarm] Food search, PR 3 of 4: recipe pipeline and 50 VN / ID dishes, all pending review
- [x] [swarm] Food search follow-up: plain table foods rank before calculated dishes, plain chicken, shrimp and crab named in dish names
- [x] [swarm] Food search, PR 4 of 4: switch on the approved dishes (all 50, An, 2026-12-24)
- [x] [manual] Review the 50 calculated dishes (`docs/foods/dish-review.md`), best by someone who knows nutrition and cooks them; check the dish names in vi / id / es / pt too. PR 4 switches on the approved ones
- [ ] [manual] Native-speaker review of the food names in `tool/foods/names.tsv` and `tool/foods/dishes.tsv` (vi / id / es / pt, machine-drafted), before production
- [ ] [manual] Ask NEPA (taco@unicamp.br) for written confirmation of commercial use of TACO; if refused, remove its `kFoodSources` entry and `assets/foods/taco.tsv`
- [x] Export meal log as CSV (split 2026-12-23)
  - [x] CSV encoder in `lib/features/meal_log/domain/meal_log_csv.dart` (pure Dart: one row per item, low / high estimate pairs, RFC 4180 quoting, CSV-injection guard, UTF-8 BOM, date range) + unit tests (PR #21)
  - [x] Settings > "Export your log (CSV)": system "save as" screen (`ACTION_CREATE_DOCUMENT`, no permission, no new dependency), column headers in en / vi / id / es / pt, no numbers in the file while they are hidden (PR #36)

## Phase 3 — monetisation

- [x] [swarm] Paywall (reused from FitPix), weekly / yearly 3-day trial; no lifetime plan at launch (PR #26)
- [x] [swarm] Free scan limit per day: 2, app counter for display, server enforces (PR #26)
- [x] [swarm] Pro fair-use cap on scans: 8 / day, 150 / month (app PR #26, server PR #28)
- [x] [swarm] Server scan counters + daily spend kill switch on the proxy (Upstash Redis over REST) (PR #25)
- [x] [swarm] Backend entitlement check before calling the AI (cloud option only) (PR #28)
- [x] [swarm] Play Integrity check on the proxy (PR #31)
- [ ] [manual] Set up Play Integrity: Google Cloud project link, service account, Vercel env values (`backend/README.md`)
- [ ] [manual] Add Upstash Redis to the Vercel project (Marketplace) so its env values exist
- [x] [manual] Decide the lifetime plan: dropped at launch (An, 2026-12-23)
- [ ] [manual] Create RevenueCat project, Play products (weekly, yearly 3-day trial), API key

## Phase 4 — Play Store readiness

- [x] [swarm] Icon, adaptive icon, splash (PR #27)
- [x] [swarm] Signing config + R8 rules (placeholders only; guide in `docs/release.md`) (PR #29)
- [x] [swarm] Privacy policy (PR #30)
- [ ] [manual] Review the privacy policy, remove its DRAFT line, host it at a public URL, set the support email in Play Console
- [x] [swarm] Data Safety sheet final (`docs/store/data_safety.md`) (PR #30)
- [x] [swarm] Store listing + screenshot captions in en / vi / id / es / pt (with disclaimer) (PR #23)
- [ ] [manual] Create upload keystore and `key.properties` (never committed)
- [ ] [manual] Play Console health apps declaration
- [ ] [manual] Native-speaker review of vi / id / es / pt strings
- [ ] [manual] Native-speaker review of the store listing (id / es / pt)
- [ ] [manual] Native-speaker review of id / es / pt strings (SNC-12)
