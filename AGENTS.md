# AGENTS.md — rules for every AI agent working on SnapCal

The app is **SnapCal** (applicationId `com.anngolabs.snapcal`, see
"Decisions An needs to make"); the repository is `annt95/snapcal`.

This repo is worked on by several agents: the Claude feature swarm (lead session),
Claude (scheduled nightly task), the Antigravity CLI `agy` (dispatched by the Claude
lead or by An), and Antigravity / Gemini in Android Studio with An at the keyboard.
All of them follow this file. The owner is An (GitHub: annt95). Only An and the Claude
swarm lead merge into `main` (An authorised the lead to merge its own PRs and `agy` PRs
once the review loop below ends clean and CI is green, without asking An again, except
in the cases listed there).

## Product

SnapCal is an Android-first food photo calorie estimator sold via subscriptions on
Google Play. The user takes or picks a photo of a meal; the app estimates calories and
macros (protein, carbs, fat) and shows them as an **estimate range, never an exact
number**. The user can fix portions and items, keep a meal log and see a daily summary.
No account.

It is app 3 of an 11-app portfolio. Reuse FitPix's core (theme, router, prefs, killable
isolate) and pro feature (paywall, entitlement, free limits, RevenueCat) instead of
writing new ones, and keep shared code easy to copy into the next apps.

How the photo is recognised is decided in `docs/pipeline/00-brief.md`: a cloud AI
vision model (Gemini 3.1 Pro) behind our own proxy in `backend/` (Vercel Functions).
Agents follow the brief and do not re-open that choice.

## Decisions An needs to make

Decided by An on 2026-12-20 (chat), recorded in `docs/pipeline/00-brief.md`:

- **Recognition:** cloud AI through our own proxy. Model **Gemini 3.1 Pro**, paid tier.
  The proxy reads the model ID from the env var `GEMINI_MODEL` (today
  `gemini-3.1-pro-preview`); the app never names a model.
- **Backend:** Vercel Functions (TypeScript) in `backend/` of this repo. Vercel project
  `snapcal-proxy`, Root Directory `backend`, region `sin1`. The key is the env var
  `GEMINI_API_KEY` (Sensitive), added by An on Vercel. The key is never in the app, the
  repo, a log or a PR.

Decided by An on 2026-12-23 (chat); monetisation details in `docs/pipeline/03-monetisation-decisions.md`:

- **applicationId** (SNC-04): `com.anngolabs.snapcal`. Changed by An on 2026-12-23 (chat),
  before any Play upload: every one of An's apps uses `com.anngolabs.<app>` as
  applicationId, namespace and Kotlin package. Do not change it again: it is permanent
  after the first Play upload. The proxy checks the same ID (`backend/src/integrity.ts`).
- **Lifetime plan:** dropped at launch.
- **Scan limits (starting values, env on the proxy):** free 2 / day; Pro 8 / day and
  150 / month.
- **AI spend cap:** 10 USD / day for the whole proxy.
- **Counter store:** Upstash Redis through the Vercel Marketplace, over REST (`fetch`).
- **Cost warning (re-check with measured numbers before production).** Gemini 3.1 Pro costs about
  **0.01–0.03 USD per scan** (estimate, not measured: 2 USD in / 12 USD out per 1M
  tokens, thinking tokens billed as output), 7–20 times the Flash-Lite figure in the
  brief. At that cost the yearly plan (about 0.71 USD net a month) can lose money for a
  user who scans a few times a day. The PR that adds the limits restates this.

## Who does what

| Agent | Allowed work | Branch prefix |
| --- | --- | --- |
| Claude feature swarm (lead) | Tech lead: sprint planning, `[swarm]` tickets, feature work (or hands a planned phase to `agy`), anything in `lib/core/**`, paywall / entitlement / free limits (or reviews `agy`'s planned phase there), the backend proxy, Android manifest and Gradle, signing, CI and release workflows; pushes and opens `agy` PRs; merges `agy` PRs and its own PRs only on the terms above (review loop) | `snc-NN-…`, `phase-N-…`, `chore/` |
| Antigravity CLI `agy` | `[agy]` tickets: docs, l10n copy, missing tests, lint fixes, small isolated bug fixes; feature phases the lead hands it with a written plan (see below); read-only review of Claude PRs it did not write | `agy/` |
| Claude nightly task | Next unchecked task in `TASKS.md` (one task per PR) | `auto/` |
| Antigravity / Android Studio (An at the keyboard) | Anything An asks for interactively | `dev/` or An's choice |

- New features come only from `TASKS.md` or the current sprint. No agent starts a feature
  that is not listed there.
- Tasks and sprint tickets marked `[swarm]` belong to the feature swarm; other agents skip them
  and avoid the files those phases touch (the feature folder named in the ticket,
  `lib/core/**`, `backend/**`) until the phase PR is merged. Exception: a phase the lead
  hands to `agy` (see below); the lead notes the hand-over in the ticket or `TASKS.md`
  entry, or in the plan file.
- Never work on another agent's branch. Never push to `main`. Only An and the swarm lead merge.
- One concern per PR. Keep PRs small enough to review on a phone.
- If two agents would touch the same files, stop and leave a note in the PR instead.
  Exception: ticking your own ticket's checkbox in the sprint file or `TASKS.md`.

### Claude and `agy` — how the work is split

- **Claude lead decides who does what.** When a sprint is opened, each sprint ticket
  gets `[swarm]`, `[agy]`, `[owner]` or no tag. Untagged *sprint* tickets go to the
  Claude lead, unless the lead hands one to `agy` in the ticket text. Untagged items in
  the `TASKS.md` backlog stay open to the nightly task.
- **Always forbidden for `agy`**, whatever the job: `lib/core/**`, `android/**`,
  `backend/**`, `pubspec.yaml`, committing `pubspec.lock` (`flutter pub get` may touch it
  locally), `.github/**`, signing, secrets, and adding any dependency. If a job turns out
  to need one of these, or a file outside its scope, `agy` stops and says so in its final
  report.
- **Small jobs (`[agy]` tickets)** with a clear acceptance check: docs, ARB / store copy,
  missing unit or widget tests (any file under `test/`, for any code), `flutter analyze`
  fixes, and bug fixes that stay inside one feature folder. A small job never touches
  paywall / entitlement / free-limit / purchase code under `lib/`.
- **Planned feature phases.** The lead may hand `agy` one phase of a written plan. The
  prompt names the plan file, the phase, the exact files in scope and the acceptance
  criteria; `agy` edits only those files and their tests. This may include paywall /
  entitlement / free-limit / purchase code under `lib/` (never `lib/core/**`).
- **The gate.** Any `agy` PR that is a feature phase or touches paywall / entitlement /
  free-limit / purchase code under `lib/` is merged only after: the lead's own review and
  checks; a swarm review of the final diff (`qa-agent` and `security-agent`, plus
  `performance-agent` when runtime code changed); and An's approval in the PR or in chat.
  After An approves, the lead squash-merges (or An merges). The lead never merges it on
  its own.
- **Take-over.** If the lead finishes an `agy` job itself, it branches from `agy`'s
  commits onto its own branch (it does not commit on `agy/…`). Every take-over PR gets
  the swarm review in place of an `agy` review, since `agy` does not review code it
  wrote; it also needs An's approval whenever it would be gated as an `agy` PR.
- **What `agy` delivers.** The lead creates a git worktree on an `agy/snc-NN-…` branch
  (`agy/phase-N-…` for a phase without a ticket ID) and runs `agy` inside it (never in
  the lead's checkout). `agy` edits, runs the checks, commits on that branch and ends
  with a short report: what changed, check results, anything it could not do. `agy` has
  no GitHub access: the lead pushes the branch and opens the PR, titled `[agy] SNC-NN …`
  (`[agy] Phase N …` without a ticket ID), with `agy`'s report in the description.
  One ticket or phase per PR; review-fix runs stay on the same branch.
- **How the lead runs `agy`** (rules for the caller, not something `agy` can enforce
  on itself): headless (`agy -p …`), never with `--dangerously-skip-permissions`.
  File edits are allowed only inside the worktree; shell commands only for `git`,
  `dart`, `flutter` (their own caches and `.git/worktrees/…` are fine). Read-only
  reviews get no write or command permission.
- **Review loop.** `agy` never merges and never pushes. Every PR is reviewed before merge:
  - `agy` PRs and take-over PRs: the lead reviews the diff and re-runs `dart format`,
    `flutter analyze` and `flutter test` itself; for gated PRs and every take-over PR it
    also runs the swarm review. All findings (the lead's and the swarm's) go into a PR
    comment headed `review (round N)`, each rejected high or medium one with a one-line
    reason. Accepted findings go back to `agy` in a new run on the same branch (for a
    take-over PR, the lead fixes them itself); after the fix commits, the lead re-runs its
    checks and every required swarm reviewer on the final diff. Clean means no unresolved
    high or medium finding; low findings never block. If round 3 is not clean, or the lead
    rejects a swarm high or medium finding, the lead asks An in the PR.
  - `[swarm]` and other Claude PRs (take-over PRs excepted, see "Take-over"): the lead
    runs a read-only `agy` review of the PR diff (`agy -p … --output-format json`, no
    write or command permission) and posts the findings as a PR comment headed
    `agy review (round N)`. For these PRs:
    - **Fix loop.** The lead fixes every finding it accepts, pushes, and runs the `agy`
      review again on the full PR diff. A finding the lead rejects gets a one-line reason
      in the PR comment, and that reason goes into the next round's prompt. Low findings
      may be fixed or noted and never block.
    - **Clean.** The loop ends clean only when a round returns no high or medium finding,
      accepted or rejected. If `agy` repeats a rejected high or medium finding after
      seeing the reason, the lead stops and asks An in the PR. Same if round 3 still has
      any high or medium finding.
  - **Merge.** When the review is clean (for Claude PRs: the loop ended clean) and CI is
    green, the lead merges (squash) without asking An. It still asks An first when the PR
    adds a dependency An has not approved in writing, changes the Stack below, touches
    signing or secrets, tags / publishes a release, lists an open "Decision An needs
    to make", or is a gated `agy` PR or gated take-over PR (see "The gate" and "Take-over").
  - Not covered: nightly `auto/` PRs and Dependabot PRs (branch `dependabot/…`).
    An reviews and merges those.
- **Reporting.** Agent output is a claim, not proof. Before reporting a ticket done to
  An, the lead checks the result itself.

## Task list

- **Current sprint: `docs/sprints/sprint-01.md`** (roadmap: `docs/sprints/roadmap.md`).
  Tickets are `SNC-NN`; one PR per ticket, with the ticket ID in the PR title, ticked in
  the same PR. `[owner]` tickets are An's; `[swarm]` tickets belong to the Claude swarm;
  `[agy]` tickets are dispatched to the Antigravity CLI by the Claude lead.
- `TASKS.md` is the backlog, grouped by phase, using `- [ ]` / `- [x]` checkboxes.
- Items tagged `[manual]` are An's (Play Console, RevenueCat, backend keys, testers, store
  upload, payments). Agents skip them.
- Tick a task in the same PR that completes it. If a task is too big, split it in `TASKS.md` first.

## Stack (do not change without asking in the PR)

- Flutter stable, Dart null safety, Material 3, light + dark theme
- State: Riverpod. Routing: go_router
- Payments: RevenueCat (`purchases_flutter`); products: weekly 0.99 USD, yearly 9.99 USD
  (3-day trial), no lifetime plan at launch (see above)
- Food recognition: Gemini 3.1 Pro (paid tier) called **only through our backend
  proxy** (the API key never ships in the app); model ID from the proxy's
  `GEMINI_MODEL` env var. No ML Kit segmentation, no on-device model in v1.
- Backend proxy: Vercel Functions (TypeScript, Node) in `backend/`; it holds the AI key,
  checks the RevenueCat entitlement and enforces scan limits. The proxy URL reaches the
  app through `--dart-define`, never hard-coded
- Heavy work (image decode / resize before upload or inference) runs in isolates
  (`Isolate.run` / `compute`, or FitPix's killable isolate); the UI thread never decodes
  or encodes images
- Meal log: local storage on the device
- Localization: ARB files, languages `en`, `vi`, `id`, `es`, `pt`; no hard-coded user-facing strings
- Structure: `lib/core/` (theme, routing, prefs, paywall, utils) and
  `lib/features/<feature>/{data,domain,presentation}`

Adding a dependency requires a short justification in the PR description and An's
approval before merge.

## Google Play rules agents must respect

- Use the Android Photo Picker. Do NOT request `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`,
  `READ_EXTERNAL_STORAGE` or `MANAGE_EXTERNAL_STORAGE`.
- `CAMERA` only for in-app capture, asked when the user opens the camera. No microphone
  (`RECORD_AUDIO` removed). Camera hardware is `required="false"`.
- SnapCal does not save or export photos to the gallery, so no storage write permission.
- No analytics, ads or tracking SDKs unless `TASKS.md` says so. No other SDK may collect or send data.
  The Data Safety form follows `docs/store/data_safety.md`. If cloud AI is chosen, that
  sheet must declare that meal photos are sent to our proxy (and the AI provider) to get
  the estimate. Update the sheet in the same PR as any change that alters what is
  collected or sent.
- Health: the app shows a "not medical advice" disclaimer (onboarding, result screen,
  settings, store text) and An files the Play Console health apps declaration.

## Responsible design (calorie app)

These rules apply to every screen, string and store text. A PR that breaks one is not clean.

- **Always an estimate.** Calories and macros are shown as a range (e.g. "450–600 kcal")
  with an "estimate" label. Never a single exact number as if measured.
- **Safe targets.** Never suggest a daily target under 1,200 kcal, for anyone. If the
  user types a low target themselves, show a caution and ask them to confirm before saving.
- **No shame or guilt.** No wording like "bad", "cheat", "guilty", "you failed". No red
  "over budget" alarms; going over a target is shown in neutral colours and words.
- **No rewards for eating less.** No streaks, badges or rewards tied to eating less or
  staying under a target.
- **Hide numbers.** An optional mode that hides calorie numbers and shows only the meal log.
- **Adults only.** Not for under-18s: an age gate in onboarding.
- **Not medical advice.** A clear disclaimer; the app does not diagnose or treat anything.
- **Help resources.** Settings has a link to help resources (e.g. eating-disorder support).

## Before opening a PR

1. `flutter pub get`
2. `dart format .`
3. `flutter analyze` — zero errors and zero warnings
4. `flutter test` — all green; new logic gets unit tests (calorie ranges, portion maths,
   target checks, limits, daily summary)
5. If any step could not run, say so clearly in the PR.

## PR description

- Title: `[auto] …`, `[agy] …` or a plain title for manual work; sprint
  tickets include the ID, e.g. `[agy] SNC-02 …`
- What changed, and why
- How An can test it on a real Android device (steps)
- Results of analyze/test
- Decisions An needs to make

## Secrets — never commit

Keystores (`*.jks`, `*.keystore`), `key.properties`, `google-services.json`,
RevenueCat API keys, AI provider keys, backend secrets, any other API keys. Use
placeholders and `--dart-define`, `local.properties` or the backend's own secret store,
keep them in `.gitignore`, and mention in the PR what An must fill in.
