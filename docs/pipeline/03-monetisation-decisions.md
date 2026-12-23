# Phase 3: monetisation decisions for An

Status: **decided by An on 2026-12-23 (chat)**, taking the recommended option of each item:

| Item | Decision |
|---|---|
| D-A economics | Measure real cost first in closed testing; limits are env values on the proxy. Model stays Gemini 3.1 Pro, prices unchanged |
| D2 lifetime | Dropped at launch (left out of the RevenueCat offering) |
| D3 limits | Free 2 / day; Pro (weekly, yearly, trial) 8 / day and 150 / month |
| D4 spend cap | 10 USD / day, whole proxy |
| D5 counter store | Upstash Redis through the Vercel Marketplace, called over REST with `fetch` (no new dependency) |

Known risk, accepted for the test phase: at the estimated 0.02 USD per scan, a yearly
user who scans more than about once a day costs more than they pay. Revisit with the
measured numbers before the production release. The analysis below is kept as written.

Phase 3 code (free daily limit, Pro fair use, server counters, spend kill switch,
RevenueCat entitlement on the proxy) waited for the answers above. The paywall itself is
already in the app (from the FitPix scaffold); it shows whatever products the
RevenueCat offering contains, so dropping lifetime needs no code change.

All money figures are **estimates, not measured**. Gemini 3.1 Pro price used:
2 USD per 1M input tokens, 12 USD per 1M output tokens (thinking billed as output),
which gives about **0.01–0.03 USD per scan**; the middle case below is **0.02 USD**.
Net revenue assumes a 15% Play service fee (*unverified*) and the brief's prices
(weekly 0.99, yearly 9.99, lifetime 19.99 USD).

## What one user costs vs what they pay (0.02 USD / scan)

| Plan | Net per month | Scans per month that use up the net | Per day |
|---|---|---|---|
| Weekly 0.99 | 3.64 USD | 182 | ~6 |
| **Yearly 9.99** | **0.71 USD** | **35** | **~1.2** |
| Lifetime 19.99 (one-off 16.99 net) | — | 850 in total | 1/day ≈ 28 months |
| Free user, 2 scans/day all used | 0 | costs 1.20 USD / month | — |

At 0.01 USD the yearly break-even is ~70 scans a month (~2.3/day); at 0.03 USD, ~24
(<1/day). **The yearly plan loses money for anyone who scans a meal or two every day.**
That is the core decision, before the caps.

## D-A: fix the economics (pick one or combine)

1. **Measure first (recommended to do anyway).** Closed testing with the proxy logging
   token usage per scan (it already logs token counts, never the photo). Two weeks of
   real numbers replace these estimates. Caps below start conservative and are env
   values on the proxy, so they change without an app release.
2. **Cheaper model for most scans.** Gemini Flash-class models cost roughly 7–20× less
   per scan (brief). Option: Flash by default, Pro only when Flash returns low
   confidence. This changes An's 2026-12-20 model decision, so it is An's call.
3. **Raise the yearly price** (e.g. 19.99–29.99) — breaks the shared price grid of the
   10-app portfolio.
4. **Tighter Pro caps** (below). Soft wording only (Responsible design).

## D2: lifetime plan

| Option | Note |
|---|---|
| **Drop at launch (recommended at Pro pricing)** | Add later with measured cost; just leave it out of the RevenueCat offering |
| Keep, capped 5/day, 100/month | ~8 months of heavy use burns the net at 0.02 |
| Keep at 39.99+ | Breaks the price grid |

## D3: scan limits (server-enforced; app shows the count)

| Who | Recommended start | Brief's old (Flash-Lite) proposal |
|---|---|---|
| Free | **2 / day** (no first-day bonus until cost is measured) | 2 / day + 3 bonus on day 1 |
| Pro (weekly, yearly, trial) | **8 / day, 150 / month** | 20 / day, 400 / month |
| Lifetime (if kept) | 5 / day, 100 / month | 10 / day, 200 / month |

The app today has `kFreeScansPerDay = 3` as a placeholder; it becomes the server value.
At 0.02 USD, 150 scans is 3.00 USD a month: covered by an average weekly subscriber over a month (3.64 net), **not** by
yearly. A weekly user who scans the full 8 every day costs 1.12 USD that week against
0.84 net.

## D4: maximum AI spend per day (global kill switch)

Proxy sums `token usage × price env` per UTC day; over the limit every scan gets the
existing `disabled` (503) answer and the app shows the "scanning is paused" message.
**Recommended start: 10 USD / day** (~500 scans) during closed and open testing, raised
with paying users. The proxy needs the price per token as env values
(`PRICE_IN_PER_MTOK`, `PRICE_OUT_PER_MTOK`), so a price change needs no deploy.

## D5: where the counters live

Counters needed: per RevenueCat user ID per day / month, per install per day, per IP per
day, global spend per day. They must be atomic (two scans at once).

| Option | New service | New dependency | Note |
|---|---|---|---|
| **Upstash Redis via Vercel Marketplace (recommended)** | yes | `@upstash/redis` (or plain REST `fetch`, no dependency) | Atomic `INCR` + expiry; free tier size *unverified*; region near `sin1` |
| Supabase Postgres | yes | none if called over REST | Heavier for counters; good if we later need accounts |
| Vercel Edge Config / Blob | — | — | Not suitable: not built for frequent atomic writes |

Without a store the proxy cannot enforce any limit: an app-side counter is reset by
clearing app data.

## What happens next

One PR per item, each stacked on the backend PR (#10, approved by An on
2026-12-23):
1. Counters + limits + kill switch on the proxy (needs D3, D4, D5).
2. RevenueCat entitlement check on the proxy (`REVENUECAT_SECRET_KEY`, Sensitive, added
   by An on Vercel; cached in the D5 store for 10 minutes).
3. App: limits read from the proxy's answer; paywall and Pro fair-use copy.
4. Play Integrity (separate; needs a Google Cloud project link, `[manual]`).

Also still `[manual]` for An: RevenueCat project, Play products, API keys.
