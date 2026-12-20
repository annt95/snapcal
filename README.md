# SnapCal

Snap your meal, get a calorie estimate.

Android-first Flutter app. Take or pick a photo of a meal; SnapCal estimates calories
and macros as a range, keeps a meal log and shows a daily summary. No account needed.
Estimates only — not medical advice.

## Develop

```
flutter pub get
flutter analyze
flutter test
flutter run
```

Estimating a meal needs the proxy in `backend/`. Pass its URL (and the Phase 1 dev token)
at build time; both are placeholders here, never commit real values:

```
flutter run --dart-define=SNAPCAL_PROXY_URL=https://<prod-url> --dart-define=SNAPCAL_PROXY_TOKEN=<token>
```

Without `SNAPCAL_PROXY_URL`, debug builds use a fake estimator and release builds report
that scanning is not available. Add `--dart-define=APP_VERSION=<version>` to set the
`X-SnapCal-Client` header.

Agent rules: `AGENTS.md`. Backlog: `TASKS.md`. Project docs (brief, plan, phase
reports) live in `docs/pipeline/`; sprints in `docs/sprints/`.
