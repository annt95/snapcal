# SnapCal Play Store listing

One file per language: [en](en.md), [vi](vi.md), [id](id.md), [es](es.md) (Latin American), [pt](pt.md) (Brazil).
The listing describes the app including history, favourites and manual entry, so publish it only with a build that has those (and onboarding and the translations).

## Character limits

| Language | App name (max 30) | Short description (max 80) | Full description (max 4000) | Captions (6-8) | Longest caption (max 40) |
| --- | --- | --- | --- | --- | --- |
| en | 29 | 74 | 1787 | 8 | 38 |
| vi | 24 | 70 | 1842 | 8 | 39 |
| id | 25 | 65 | 1953 | 8 | 39 |
| es | 27 | 71 | 2110 | 8 | 37 |
| pt | 25 | 67 | 2076 | 8 | 37 |

Counts are Unicode code points. To recount, run from the repository root (Git Bash):

```bash
python - <<'PY'
import re, pathlib
for k in "en vi id es pt".split():
    t = pathlib.Path(f"docs/store/listing/{k}.md").read_text(encoding="utf-8")
    name, short, full, caps = re.findall(r"```text\n(.*?)\n```", t, re.S)
    c = [len(x) for x in caps.split("\n")]
    print(k, len(name), len(short), len(full), len(c), max(c))
PY
```

Output columns: language, app name, short, full, number of captions, longest caption.

## Play policy checks done

Checked by reading the text against `AGENTS.md` and the brief. This is not a Play review.

- App name within 30 characters; no emoji, all-caps, price or ranking words.
- No superlatives, competitor names, testimonials, download calls or keyword lists.
- No weight-loss promise, no "burn" / "guilt-free" / "cheat" wording, no before/after, no target numbers, no health claims.
- Calories and macros are described as estimates and ranges.
- AI-generated content: results come from an AI model, can be wrong, and can be edited.
- Disclaimer in every language: estimates, not medical advice, not for under-18s, not for diagnosing or treating a condition, support resources in Settings (no URL or helpline named).
- Photo handling matches the privacy policy and `docs/store/data_safety.md`: the photo goes to our server and Google Gemini. No "never leaves your phone" claim.
- Not mentioned: food database search, barcode, accounts (except "no account needed"), sync, prices, the exact scan limits, lifetime plan, CSV export.

## Before publishing

- Native-speaker review of id / es / pt (tracked in `TASKS.md`), and a read-through of vi.
- Confirm Google's paid-tier data terms (see `data_safety.md`): the listing only says that **we** do not store or log the photo.
- Confirm the help-resources URL used in Settings.
- The app has a free daily scan limit and a subscription. The listing says nothing about either until limits and prices are decided; add that then.
- Screenshots must show the screens their captions name.
