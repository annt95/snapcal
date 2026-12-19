# SnapCal — Owner brief (stage 0)

As of 2026-12-19. Research stage only: no code yet. Figures marked *unverified* were not
confirmed on a page opened for this brief. Prices are USD.

## Product

SnapCal is an Android-first food photo calorie estimator, app 3 of An's subscription
portfolio. The user takes or picks a meal photo; the app names the items, estimates
portions, and shows calories and macros (protein / carbs / fat) as a **range with an
"estimate" label**. The user can fix items and portions, keep a meal log on the device
and see a daily summary. No account. Stack and core reuse follow `AGENTS.md` (Flutter,
Riverpod, go_router, ARB, RevenueCat, FitPix core and pro feature).

## Target users & markets

- Adults (18+) who want quick, low-effort meal awareness, not clinical tracking.
- Markets: Vietnam, Indonesia, Latin America (es), Brazil (pt), plus English.
- Main product risk: home-style Vietnamese / Indonesian dishes (shared plates, broths,
  rice + many sides, hidden oil). Published accuracy studies use mostly Western or
  cafeteria food, so expect worse accuracy here until we test (see below).

## Core features v1 vs later

| v1 | Later |
| --- | --- |
| Camera capture (CAMERA asked on open) + Android Photo Picker | Barcode scan for packaged food (Open Food Facts, see licensing) |
| Cloud estimate: items, portion range (g), kcal range, macro ranges | Grounding table of common VN/ID/LatAm dishes to tighten ranges |
| Edit items / portion (S/M/L or grams), re-calc locally | Text-only "describe your meal" entry |
| Local meal log, daily summary (ranges summed) | Health Connect export (needs extra Play declarations) |
| Optional daily target (≥1,200 kcal rule), hide-numbers mode | Weekly trends (neutral, no streaks) |
| Paywall, free limits, fair-use caps, "report a result" button | Multi-photo meals, before/after leftovers |
| Onboarding: 18+ gate, disclaimer, data notice (photo leaves device) | |

## Recognition approach

Assumptions for one scan: photo resized on device (isolate) to ~1024 px long edge,
JPEG q≈80; prompt ≈600 text tokens; JSON output ≈400 tokens (more if the model "thinks").

| Option | Model / tech | Est. tokens in / out | Est. cost per scan | Accuracy notes | Latency |
| --- | --- | --- | --- | --- | --- |
| (a) Cloud LLM via proxy | Gemini 3.1 Flash-Lite ($0.25 in / $1.50 out per 1M, no promo dates) | 560–1,120 image (media_resolution medium/default) + 600 / 400–800 | **$0.0009–0.0016** | Same family as studies below; not benchmarked itself | 2–5 s *unverified* |
| (a) | Gemini 2.5 Flash-Lite ($0.10 / $0.40) | ~1,000 / 400 | ~$0.0003 | Older model; may be retired sooner *unverified* | 1–3 s *unverified* |
| (a) | Gemini 3.6 / 3.8 Flash ($0.75 / $3.75 until 2026-12-31, **$1.50 / $7.50 from 2027-01-01**) | ~1,700 / 800 | ~$0.0085 (2027 price) | Stronger model; price doubles on Jan 1 | 3–6 s *unverified* |
| (a) | Claude Haiku 5.5 ($0.10 / $0.50 per 1M for prompts ≤100k) | ~1,400–3,500 image *unverified* + 600 / 400 | **$0.0004–0.0006** | High-res image tier uses ~2.5× the image tokens of Haiku 4.5 (third-party report) | 2–4 s *unverified* |
| (a) | GPT-5.4 mini ($0.75 / $4.50) | ~1,229 image (1024², 1.2× multiplier) + 600 / 400+ | ~$0.003+ | GPT-4o-class models best in published studies | 3–8 s *unverified* |
| (b) On-device | MobileNet food classifier (2,023 dishes, 224 px, TFLite) or ML Kit image labeling | 0 | $0 | Names a dish only; **no portion or calorie estimate**; training set skewed to North American food. Portion needs depth/RGB-D research models (Nutrition5k, DPF-Nutrition), not production-ready on generic phones | <100 ms |
| (c) Hybrid | On-device classifier for a quick label + cloud LLM for portions | as (a) | as (a) | Adds a second model and app size for little gain in v1 | — |

Published accuracy of LLMs on food photos (why ranges are mandatory):
- GPT-4o and Claude 3.5 Sonnet: ~36% mean absolute percentage error (MAPE) for energy;
  Gemini 1.5 Pro 64–110% (standardised food photos, PMC12513282).
- GPT-4o on Nutrition5k: ~51% calorie MAPE from the image only, ~29% when given
  ingredient masses; total mass is the single most useful cue (VT thesis).
- Gemini 2.5 Flash carbs MAPE 56.6% from phone photos, 20% when true weight is given (ODU).
- Context (location, menu, dish names) lowers error (arXiv 2507.07048, Finnish cafeteria study).

> **Superseded on 2026-12-20:** see "Decisions (An, 2026-12-20)" below (Gemini 3.1 Pro, Vercel). Kept for the record.

**Recommendation for v1: (a) cloud vision LLM behind our proxy**, model-agnostic adapter,
default **Gemini 3.1 Flash-Lite** (stable price, structured JSON output) with **Claude
Haiku 5.5** as the A/B alternative (cheaper on paper). Pick the default after a
50–100 photo eval set of VN / ID / LatAm home meals (`[owner]` photos with weighed
portions if possible). Prompt asks for items, grams low/high, kcal low/high, macros
low/high, confidence, and uses the user's locale and dish-name hints. The app widens any
range narrower than ±20% (rule in domain code, unit-tested). Use the **paid** Gemini tier:
on the free tier, prompts and responses can be used to improve Google's products.

## Cost model & limits

> **Superseded on 2026-12-20:** these figures assume Flash-Lite. For Gemini 3.1 Pro see "Cost warning" below; the caps here are open questions, not decisions.

Per-scan cost assumed **$0.0015** (Gemini 3.1 Flash-Lite upper estimate) and **$0.0085**
(Flash, stress case). Play service fee on subscriptions assumed 15% *unverified here*.

| Item | Flash-Lite ($0.0015) | Flash ($0.0085) |
| --- | --- | --- |
| Pro user, 5 scans/day (150/month) | $0.23 / month | $1.28 / month |
| Pro user at cap 20 scans/day (600/month) | $0.90 / month | $5.10 / month |
| Weekly plan net ≈ $0.99 × 4.33 × 0.85 = $3.64 / month | 6% of net | 35% of net |
| Yearly plan net ≈ $9.99 × 0.85 / 12 = $0.71 / month | **32% of net** | **> net (loss)** |
| Lifetime net ≈ $16.99, at 5 scans/day | 74 months to burn it | 13 months |
| Lifetime, heavy user 20/day | 19 months | 3 months |
| Free user, 2 scans/day, all used | $0.09 / month | $0.51 / month |
| Proxy hosting (see Backend) | $0–25 / month total | same |

Takeaways: with a Flash-Lite-class model the yearly plan is fine at normal use; a
Flash-class model makes yearly and lifetime loss-making. Lock the model price class into
the plan and cap usage.

Proposed caps (server-enforced, per RevenueCat app user ID + install):
- **Free:** 2 scans/day, plus 3 bonus scans on first day (to see value). Edits and log are free.
- **Pro (weekly / yearly / trial):** fair use 20 scans/day, 400/month; soft message, no hard error copy.
- **Global kill switch:** daily spend budget on the proxy (e.g. $10/day) and per-IP limits.

## Pricing decision for An

Weekly 0.99, yearly 9.99 (3-day trial) are viable with the recommended model.
Lifetime 19.99 options:

| Option | Rule | Risk |
| --- | --- | --- |
| A. Keep, same caps | 20/day, 400/month | Heavy user ≈ 19 months to burn net at Flash-Lite; loss if model price rises |
| **B. Keep, capped (recommended)** | 10/day, 200/month; "fair use" in store text and paywall | ≈ 56 months at $0.0015/scan; still limited if we must move to a Flash-class model |
| C. Raise price | 29.99–39.99 with A's caps | Breaks the "same as apps 1–9" price grid |
| D. Drop at launch | Add later with real cost data | Fewer impulse buys in low-price markets |

## Data sources & licensing

| Source | License | Use in SnapCal | Caveats |
| --- | --- | --- | --- |
| USDA FoodData Central | Public domain, CC0 1.0; citation requested | Per-100 g values for a grounding table; API 1,000 req/hour per IP with a key | US foods; few VN/ID dishes; bundle data, don't call per scan |
| Open Food Facts | ODbL (attribution + share-alike); images CC BY-SA | Later: barcode lookup of packaged food | Mixing OFF data into our own DB makes that DB ODbL; show "© Open Food Facts contributors" on screens using it |
| Vietnamese FCT (National Institute of Nutrition, 2007 / 2019) | Not published under an open license; contact the institute | Ideal for VN dishes | Needs written permission before copying values *unverified* |
| ASEAN FCT (2000) / Indonesian TKPI | Obtain via ASEANFOODS / national centres | Reference for ID / SEA dishes | Old data; terms unclear *unverified* |
| LLM's own knowledge | Provider terms | v1 primary source of per-dish values | Not a citable database; values must stay ranges |

v1: no bundled database; the LLM returns values, the app sums and widens ranges.
v1.1: a small curated table (~200 dishes) built only from CC0 / permitted sources.

## Backend proxy

> **Superseded on 2026-12-20:** An chose Vercel Functions in `backend/`. The abuse-protection list below still applies; the proxy never logs request bodies (images) or request headers.

| Option | Cost | Notes |
| --- | --- | --- |
| **Supabase Edge Functions (recommended)** | Free: 500k invocations/month; Pro $25/month incl. 2M, then $2 per 1M | An already uses Supabase; Postgres table for quotas and spend counters; secrets in Supabase secret store |
| Vercel Functions | Hobby is non-commercial only, so Pro $20/month (usage credit); Active CPU from $0.128/h, invocations $0.60 per 1M | Fine technically; plan cost for a commercial app |
| Cloudflare Workers | Paid $5/month incl. 10M requests, +$0.30 per 1M; no egress charge | Cheapest at scale; KV / Durable Objects for counters; new stack for An |

Waiting on the model (2–5 s) costs nothing on Supabase / Cloudflare (invocation-priced);
on Vercel, Fluid compute bills Active CPU, not idle wait *unverified detail*.

Abuse protection, in order:
1. **Server-side entitlement:** proxy calls RevenueCat `GET /v1/subscribers/{app_user_id}`
   with the **secret** key (never in the app); cache the result 10 minutes.
2. **Play Integrity API (standard requests):** default quota is 10,000 requests per app
   per day, shared across installs; request an increase before launch, and verify once
   per session / day, then issue a short-lived signed proxy token rather than checking
   every scan.
3. **Quotas:** per app user ID, per install ID and per IP, daily and monthly; global daily
   spend cap with a kill switch.
4. Size limits (≤1 MB upload, ~1024 px), JSON schema validation of model output, timeouts,
   and **no photo storage** on the proxy (process in memory, log no images).

## Play policy & Data safety

- **Health apps declaration:** required for every app on Play (even non-health apps).
  SnapCal selects "Nutrition and weight management". Health apps need a privacy policy
  link in Play Console and in the app.
- **Medical functionality:** not a medical device; "not medical advice" disclaimer in
  onboarding, result screen, settings and store text (AGENTS.md). Avoid diagnosis /
  treatment claims (diabetes dosing, etc.).
- **AI-Generated Content policy:** aimed at chatbots, image / voice generators; SnapCal's
  estimate-from-photo is arguably out of core scope, but add an in-app "report this
  result" action (cheap, matches Play's guidance that AI apps let users flag content
  without leaving the app).
- **Data safety:** meal photos are sent to our proxy and the AI provider: declare
  *Photos* collected, purpose App functionality, encrypted in transit, processed
  ephemerally and not stored; AI provider as a service provider (not "sharing")
  *unverified wording, check form*. RevenueCat: purchase history and identifiers.
  Meal log stays on device (not collected). Update `docs/store/data_safety.md`.
- **Permissions:** Photo Picker, CAMERA on demand, no media / storage permissions.
- **Target audience:** 18+ only; set in Play Console target audience and content rating;
  age gate in onboarding.

## Responsible design

Fixed in `AGENTS.md` → "Responsible design (calorie app)"; every screen and string follows it.

## Decisions (An, 2026-12-20, in chat)

These override the recommendations above where they differ.

- **Recognition:** option (a), cloud vision LLM behind our proxy. Model **Gemini 3.1
  Pro**, paid tier (no free tier exists for it in the API). The proxy reads the model ID
  from the env var `GEMINI_MODEL`; the ID in Google's docs on 2026-12-20 is
  `gemini-3.1-pro-preview` (the only 3.1 Pro ID listed; no stable ID and no shutdown date
  shown). The app never names a model.
- **Backend:** Vercel Functions (TypeScript) in `backend/` of this repo, Vercel project
  `snapcal-proxy`, Root Directory `backend`, region `sin1`. Key in the env var
  `GEMINI_API_KEY` (Sensitive), added by An on Vercel; never in the app, repo, logs or PRs.
  Note from the table above: Vercel Hobby is non-commercial only, so a paid app needs
  Vercel Pro (about 20 USD/month) *unverified for An's account*.

### Cost warning: Gemini 3.1 Pro

Price on Google's pricing page (2026-12-20), standard paid tier, prompts ≤200k tokens:
**2.00 USD per 1M input tokens, 12.00 USD per 1M output tokens; thinking tokens are
billed as output.** Rough scan: ~1,100 image + ~600 prompt tokens in (≈0.0034 USD), and
400 JSON tokens plus 400–2,000 thinking tokens out (≈0.01–0.03 USD). So one scan costs
about **0.01–0.03 USD** (*estimate, not measured*), **7–20 times** the Flash-Lite figure
used in the cost model above.

| Item | at 0.01 USD/scan | at 0.03 USD/scan |
| --- | --- | --- |
| Pro user, 5 scans/day (150/month) | 1.50 USD / month | 4.50 USD / month |
| Pro user, 20 scans/day (600/month) | 6.00 USD / month | 18.00 USD / month |
| Weekly plan net ≈ 3.64 USD / month | 41% of net at 5/day | > net at 5/day |
| Yearly plan net ≈ 0.71 USD / month | **> net at 5/day (loss)** | **loss** |
| Free user, 2 scans/day | 0.60 USD / month | 1.80 USD / month |
| Free user, 3 scans/day (scaffold `kFreeScansPerDay = 3`) | 0.90 USD / month | 2.70 USD / month |

At this price the yearly and lifetime plans lose money unless Pro limits are much lower
than the brief's 20/day, the free tier is very small, or the proxy keeps thinking low
(`thinking_level: low`) and the output short. The PR that adds the limits restates this
for An to settle.

## Open questions for An

Still open after 2026-12-20; agents ask in the PR that needs the answer and do not pick.

1. **applicationId?** (SNC-04) Recommended: `com.snapcallabs.snapcal` (can never change).
2. **Lifetime plan?** Keep, drop or cap. With Gemini 3.1 Pro, option D (drop at launch)
   or a low cap is the safe choice.
3. **Free limit?** Number of free scans per day (scaffold has `kFreeScansPerDay = 3`).
4. **Pro fair use?** Scans per day and per month.
5. **Daily spend cap?** Maximum AI spend per day before the proxy's kill switch trips.
6. **Where the counters live on Vercel?** e.g. Upstash Redis through the Vercel
   Marketplace (a new service and dependency; needs An's approval).
7. **Vercel plan?** Hobby is non-commercial only; a paid app likely needs Vercel Pro
   (about 20 USD/month, *unverified*). Confirm before the first production deploy.
8. **Eval photos?** Recommended: An collects 50 home meals (VN first) with rough weights.
9. **Play Integrity quota increase?** Recommended: request it when the closed test starts.
10. **Vietnamese FCT permission?** Recommended: skip for v1.

Closed: default model (Gemini 3.1 Pro) and backend host (Vercel, `backend/`).

## Sources (opened 2026-12-19)

- Gemini pricing: https://aistudio.google.com/docs/pricing ; Gemini 3.1 Pro model page (opened 2026-12-20): https://ai.google.dev/gemini-api/docs/models/gemini-3.1-pro-preview
- Gemini media resolution / image tokens: https://ai.google.dev/gemini-api/docs/media-resolution
- Claude pricing: https://platform.claude.com/docs/en/about-claude/pricing
- Haiku 5.5 image tier (third-party): https://mixed-news.com/en/claude-haiku-5-5-high-resolution-image-tier-visual-tokens-2-5-times/
- OpenAI pricing: https://openai.com/api/pricing/ ; image tokens: https://developers.openai.com/api/docs/guides/image-cost-calculator
- LLM accuracy: https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12513282/ ; https://vtechworks.lib.vt.edu/items/b67c2a61-f283-41ba-9602-9798306b9529 ; https://digitalcommons.odu.edu/computerscience_fac_pubs/417 ; https://arxiv.org/html/2507.07048v2
- On-device food classifier: https://github.com/thecodemancer/Food-Classification-Model ; Nutrition5k: https://arxiv.org/pdf/2103.03375
- USDA FDC: https://fdc.nal.usda.gov/api-guide
- Open Food Facts license: https://wiki.openfoodfacts.org/ODBL_License ; https://support.openfoodfacts.org/help/en-gb/12-api-data-reuse/94-are-there-conditions-to-use-the-api
- ASEAN / VN food composition: https://inmu.mahidol.ac.th/aseanfoods/publication.html
- Supabase Edge Functions pricing: https://supabase.com/docs/guides/functions/pricing
- Vercel pricing: https://vercel.com/pricing ; https://vercel.com/docs/plans/hobby-plan
- Cloudflare Workers pricing: https://developers.cloudflare.com/workers/platform/pricing/
- RevenueCat REST v1 customers: https://www.revenuecat.com/docs/api-v1/customers
- Play Integrity limits: https://developer.android.com/google/play/integrity/setup
- Play Health apps declaration: https://support.google.com/googleplay/android-developer/answer/14738291 ; Health apps policy: https://support.google.com/googleplay/android-developer/answer/16679511
- Play AI-Generated Content: https://support.google.com/googleplay/android-developer/answer/14094294 ; https://support.google.com/googleplay/android-developer/answer/13985936
