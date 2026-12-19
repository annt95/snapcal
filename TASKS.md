# TASKS.md — SnapCal backlog

Rules: see `AGENTS.md`. `[swarm]` = owned by the Claude feature swarm (one PR per
phase, plan in `docs/pipeline/02-plan.md`); other agents skip these.
`[manual]` = An only. `[agy]` = dispatched to the Antigravity CLI by the Claude lead.
Untagged items are open to the nightly task.

**Current sprint: [docs/sprints/sprint-01.md](docs/sprints/sprint-01.md)** (tickets
`SNC-NN`, one PR per ticket). Items here are kept in sync with the sprint files.

## Phase 0 — setup

- [x] [swarm] Repo rules (`AGENTS.md`, `CLAUDE.md`, `TASKS.md`, roadmap, sprint-01, Data Safety draft) + brief `docs/pipeline/00-brief.md` (this PR)
- [ ] [swarm] Flutter scaffold copied from FitPix core (theme, router, prefs, killable isolate) + pro feature (paywall, entitlement, free limits, RevenueCat) — in progress in a separate PR
- [ ] [swarm] CI: `dart format`, gen-l10n check, `flutter analyze`, `flutter test`, manifest allow-list, R8 release AAB
- [ ] [manual] Decide applicationId (proposed `com.snapcallabs.snapcal`; permanent after first upload)

## Phase 1 — core

- [ ] [swarm] Capture / import: in-app camera or Android Photo Picker; resize in an isolate
- [ ] [swarm] AI estimate via the approach chosen in the brief (backend proxy or on-device)
- [ ] [swarm] Result screen: calorie range + macros with "estimate" label; edit portion size and items
- [ ] [swarm] Meal log (local storage on the device)
- [ ] [swarm] Daily summary (range totals, neutral wording, "hide numbers" mode)
- [ ] [swarm] Onboarding: age gate (18+), "not medical advice" disclaimer, optional target with the 1,200 kcal floor and low-target caution
- [ ] [manual] Create backend project + AI provider API key (only if cloud AI is chosen)

## Phase 2 — advanced

- [ ] [swarm] History and weekly charts
- [ ] [swarm] Favourites / quick add
- [ ] [swarm] Manual entry + search in a nutrition database
- [ ] Export meal log as CSV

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
