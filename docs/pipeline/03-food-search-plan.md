# SnapCal: food search plan (stage 2, Phase 2 "Search in a nutrition database")

As of 2026-12-23. Input: `AGENTS.md`, `TASKS.md`, `00-brief.md`, `02-plan.md`, An's approval of 2026-12-23. No SRS; that approval is the requirement. "Measured" = run by the architect on the real files.

## 0. Result and PR split

The user taps **Search foods** on Home, types a name, picks a food and an amount, and saves an ordinary meal made of ranges. Offline, free, no scan counter, no AI.

| PR | Content | Ships alone because | Waits for |
|---|---|---|---|
| **1** | Build tool, USDA table, search, screen, sources text | English names already work; no-result leads to manual entry | nothing |
| **2** | TACO table + names in vi / id / es / pt for 145 common foods | Adds rows and names; no new code path | D1 before merge |
| **3** | Recipe pipeline + 50 VN / ID dishes, **all pending** + review sheet | Pending dishes are never written to the asset, so users see no change | nothing |
| **4** | Approved dishes switched on (recipe edits + rebuilt asset only) | Data only | D2: the review |

Rejected: *two PRs (table, dishes)*: TACO extraction and four languages of names need a different reviewer from the screen, and would make PR 1 too big for a phone. *Data-only first PR*: nothing usable to test.

## 1. Facts measured (two differ from the brief handed to this stage)

- FNDDS: 5,432 foods; 5,431 have all four values ("Milk, human" does not).
- **"Quantity not specified" does have weights**: 5,325 of its rows are > 0. It is FNDDS's default amount, so it becomes our "Typical amount". After the filter below only 2 foods lack one.
- **TACO's shuffling comes from `pdftotext -layout`.** `pdftotext -table -enc UTF-8` (Xpdf 4.06) on the same PDF gives all 597 foods in order. The kJ and Atwater checks then flag only alcohol (474 beer, 472 cachaça). `-layout` lost 67 rows and misaligned about 250. **Use `-table`; `taco_u8.txt` must not be used.**
- TACO energy or macros are `*` for foods 450, 457, 458, 591: dropped, so 593 have values; 23 (infant porridge cereal, adults-only app) is left out as well, so 592 ship.
- FNDDS has nearly all recipe ingredients (fish sauce, rice paper, rice noodles, coconut milk, hoisin, pate). Missing: tempeh, water spinach, jackfruit, plain flours. These come from USDA SR Legacy.
- Asset size: USDA 5,212 foods 422 KB raw / 94 KB gzip; TACO about 29 KB / 10 KB. Dishes will add under 10 KB.
- Speed on a desktop (Dart VM, 5,784 rows): parse + fold 25 ms cold, one query 1-3 ms. Not measured on a phone.

## 2. Decisions

### 2.1 One authority per rule

| Rule | The single place | Everyone else |
|---|---|---|
| Range width, cap, rounding | `NutrientRange.widened / cappedAt / roundedOutward` (existing) | call it |
| Food + grams to a meal; largest grams allowed | new `food_search/domain/food_meal.dart` `foodMeal()`, `maxGramsFor()` | sheet, tests **and the review-sheet generator** call it |
| Text folding (case, diacritics, đ) | new `food_search/domain/food_text.dart` `foldText()` | index and query both call it |
| Match and rank | new `food_search/domain/food_search.dart` `searchFoods()` | screen calls it |
| Row format | new `food_search/domain/food_row.dart` `parseFoodRow()` / `formatFoodRow()` | app reads and tool writes with the same file (it is Flutter-free, so `dart run` can import it) |
| Sources (id prefix, asset path, citation) | new `food_search/domain/food_source.dart` `kFoodSources` | Settings, portion sheet, loader, tool |
| Range to text, hidden numbers | `RangeFormatter` (existing) | call it |
| Which dishes may ship | `tool/foods/dish_compiler.dart` `isApproved()` | tool and tests |

### 2.2 The asset

One UTF-8 TSV per source, LF: `assets/foods/usda.tsv`, `taco.tsv`, `dishes.tsv`. Lines starting `#` are metadata: `#source`, `#version`, `#license`, `#url`, `#rows`. Then one food per line, 11 columns:

`id  en  vi  id  es  pt  kcal  protein  fat  carbs  portions`

- Values are per 100 g, one decimal; a single number, or `low-high` (dishes).
- `portions`: `unit:grams` joined by `|`, e.g. `typ:244|cup:244`. Units (enum `FoodUnit`): `typ`, `cup`, `tbsp`, `tsp`, `floz`, `small`, `medium`, `large`, `piece`, `slice`. Empty = grams only (all of TACO).
- `id` starts with the source: `u` + FNDDS food code, `t` + TACO number, `c` + 3 digits for our dishes. So the source of a row is its prefix and the version is in its file header.
- **Budget (test):** all files together at most 600 KB raw and 150 KB gzip. Flutter assets are deflated in the AAB.

**Swapping a source:** replace the file, or add one plus a `kFoodSources` entry (`v` is reserved for the Vietnamese institute). When an official value replaces a dish, delete its line in `tool/foods/dishes.tsv` and rebuild. Saved meals copy the numbers and never store a food id, so a swap cannot change anyone's history.

Rejected: *SQLite* (new dependency, no gain at 6,000 rows); *JSON* (bigger, slower to parse); *generated Dart constants* (bloats native code and the analyzer).

**Which FNDDS foods ship: a rule in the tool, not a hand choice.** Drop a food if it (a) lacks one of the four values, (b) is in a WWEIA category starting "Baby", "Formula" or "Human milk" (adults-only app), (c) says `as ingredient`, `for use with` or `for use on`. Clean names by removing `, NFS`, `, NS as to ...`, ` or NFS`, calorie figures ("90 Calorie"), double spaces, spaces before a comma and trailing commas, and fail if any is left; if two names become equal, keep the lower food code. Result: 5,212 kept, 220 dropped. Keep only portions whose description equals exactly one of `FoodUnit`'s source texts ("Quantity not specified", "1 cup", ...) and weighs over 0 and at most 2,500 g. The other 1,100 or so descriptions are free English text nobody could translate. Rejected: *a "common foods" subset*: FNDDS has no popularity field, and it would save under 90 KB.

### 2.3 Build tool

`dart run tool/foods/build.dart --usda <dir> --taco <taco_table.txt> [--sr <dir>]`; `--dishes-only` needs no raw files. No new package; own small RFC-4180 CSV reader. Output is sorted by source then numeric id, contains no timestamps, and is identical on every run.

The build **fails** (non-zero exit, nothing written) on: a missing column; a duplicate or badly formed id; a kept row count other than the constants in the tool (USDA 5,212; TACO 592 of exactly 597 read, numbers 1-597 in order); a negative value; kcal over 902 or a macro over 100 per 100 g; TACO kcal x 4.184 differing from kJ by more than 5; energy far from 4P + 9F + 4C (more than the larger of 25 kcal and 25%) for a TACO row other than 472 and 474, and 513 (baking powder, printed as 90 kcal with 43.9 g carbohydrate; found while building PR 2). For USDA the same Atwater gap is only counted and printed (100 rows today: alcohol, fibre, sweeteners); fail above 120. Unknown TACO tokens fail; `Tr` and `NA` are 0; `*` in kcal or a macro drops the row.

The numeric checks prove that a row's numbers belong together, **not that the name is right**. So the PR 2 author also compares 30 TACO rows with the PDF by eye (1-3, 33, 114, 221, 259, 442, 472, 520-524, 526, 534, 540, 549, 552, 556, 557, 577-586, 597), and those values go in the golden test. Known trap: vitamin-table lines can look like food rows (33 repeats); the first match wins, inside Table 1 only.

Raw files stay out of git. `tool/foods/README.md` records URL, release date, SHA-256 and the exact commands:
- USDA zip, 2024-10-31: `5ccc25ec2777a8982fbb61378a42f415316173eb11e48c9a8ba4cb19f5a4f29c`
- TACO PDF, 4th ed. 2011: `2002aec5615b5b1395aaa8fa675635bbb7f712c33f278af5e332f1cac8f108c8` (the lead adds the URL)
- SR Legacy 2018-04 (PR 3): the coder records the URL from the FDC download page and the SHA-256.

CI has no raw files, so it cannot rebuild USDA or TACO; it checks format, counts, golden rows and size. It **can** rebuild `dishes.tsv`, and does.

### 2.4 Languages

- The query is matched against **all** names of a food, so typing English works in every UI language.
- Shown name: UI language, else English, else the only one (Portuguese). When it is not in the UI language, a small tag says "English" or "Portuguese".
- When the UI is not English, a line above the results says so plainly: "Most foods are listed in English. Common foods also have a name in your language." The table is never presented as complete. PR 1 has no translated names, so its line says only that food names are listed in English; **PR 2 restores the second sentence** ("Common foods also have a name in your language.").
- PR 2 adds names for a **fixed list of 145 foods** (Appendix A) in `tool/foods/names.tsv` (`id en vi id es pt`; the build fails when `en` is not the table's name for the id), merged by the build. All are machine-drafted; the file header says "not reviewed by native speakers" and `TASKS.md` gets a `[manual]` review item.

Rejected: *machine-translating all 5,212 names* (nobody could review 20,000 strings; a wrong name gives a wrong meal); *hiding untranslated foods* (a Vietnamese user would lose 97% of the table).

### 2.5 Search

- `foldText`: lower case; đ to d; precomposed Latin-1, Latin Extended-A and Vietnamese (U+1EA0-1EF9) letters to their base letter; drop combining marks U+0300-036F (so NFD input works). Split on anything not a letter or digit.
- A food matches when **every** query word is a prefix of some word of **one** of its names. Needs 2+ characters.
- Rank, in order: name is in the UI language; if the query has diacritics, the name contains the typed words with them ("bơ" before "bò"); the English name's noun before the first comma is the last query word ("Green peas, raw" for "pea", not "Pea salad"); the query is the whole name without its parentheses, or, for a table food, the whole text of one of them ("Gà (thịt gà)" for "thịt gà"); first query word starts the name; all query words are whole words; the name opens with the query words in order ("Nước dừa không đường" before "Nước cốt dừa" for "nước dừa"); a table food before a calculated dish, unless the query is the dish's full name; shorter name; id.
- What a dish name says it leaves out ("chưa gồm cơm", "tanpa nasi", "without rice", "sin arroz", "sem arroz") is not searched: "cơm" must not find a dish through it. A query that types a dish's own wording after its name ("Rendang sapi (tanpa nasi)") is cut before it for that dish only. Return the best 50; if there are more, the list ends with "Type more to narrow the list".
- **Where it runs:** load with `rootBundle.load`, decode + parse + fold in `runKillable` (AGENTS isolate rule); the first frame shows a spinner. A query runs on the UI thread after a 150 ms debounce. On a phone 5-10 times slower than the desktop expect 125-250 ms to load and 5-30 ms per query (estimate). If the device check in section 5 shows jank, search in a long-lived worker isolate holding the index. Not a spawn per query: that copies the index and cost 10.3 ms against 6.1 ms inline on a desktop (measured).
- Memory: a few MB. The provider is `autoDispose`, so it is freed when the screen closes.
- No typo tolerance in v1. No result, or a load error: a short message and an **Add manually** button. The same button sits under the results.

### 2.6 Choosing an amount and saving

A tap opens a bottom sheet: name, language tag, source, amount chips, a grams field, the live range, "Estimate" chip, `MedicalDisclaimer`, Save.
- Chips only fill the grams field; the calculation always uses grams. Start with `typ`, else the first portion, else 100 g; with numbers hidden and no portions the user must type the grams.
- Per nutrient: `NutrientRange(low, high).scaled(g/100).widened().cappedAt(max).roundedOutward(step)`. The food's weight goes through the same steps, as for a scanned item.
- `cappedAt` would quietly understate a huge amount (2,500 g of oil is about 22,000 kcal), so `maxGramsFor(food)` gives the largest whole gram that keeps every widened value inside `estimate_bounds.dart`; above it the field says "Enter a number from 1 to {max}". Whole grams only, so "1.200" is never misread.
- Result: a one-item `MealEstimate` named with the shown name through `cleanItemName`, `confidence: medium`, saved with `mealLogTodayProvider.notifier.save`, then back to Home. It can be edited, resized and made a favourite like any other meal. No `scanCounterProvider`, no `MealEstimator`.
- **Hide-numbers:** kcal, macros and the grams on chips disappear (`RangeFormatter` returns null). The grams field stays, as in the existing grams dialog, but starts empty; empty means the selected chip.
- Result rows show **no calories**, only name and tag: fewer numbers, and no comparing foods by calories.

**`MealSource.foodTable` (new).** Storing `photo` would be a false record that cannot be repaired later (the CSV export will want it). `MealEstimate.toJson` must write `source` whenever it is not `photo` (today only for `manual`). No schema bump: today's reader already turns an unknown source into `photo` and keeps the entry, which shows the same "Estimate" chip. `isManual` stays false, so grams, macros and portion edits work unchanged.

### 2.7 Entry point, sources text, privacy

- Home: a fourth button **Search foods** between Favourites and Add manually. Route `/foods`, child of `/`, so the age gate covers it. Rejected: *inside manual entry* (users who need it would not find it).
- Settings, About, "Food data sources": a dialog like the disclaimer dialog, listing every source that has rows. The portion sheet shows the short form. Citations are proper names, kept in `kFoodSources`, not translated:
  - USDA, short "USDA FNDDS 2021-2023"; full "U.S. Department of Agriculture, Agricultural Research Service. FoodData Central: Food and Nutrient Database for Dietary Studies 2021-2023, released 2024-10-31. fdc.nal.usda.gov. CC0 1.0."
  - TACO, short "TACO, 4th ed. (NEPA/UNICAMP)"; full "Tabela Brasileira de Composição de Alimentos (TACO). 4a ed. Campinas: NEPA - UNICAMP, 2011."
  - Dishes, short from ARB: "Calculated from a typical recipe".
  - A translated line under the list: values were shortened and rounded into ranges by SnapCal, and the institutions do not endorse the app.
- **Data Safety: confirmed, no form change.** The search text is neither sent, stored nor logged. Add one paragraph ("Food search: on the device only, not declared") to `docs/store/data_safety.md`. Privacy policy unchanged.
- `disclaimerLong` says "estimates from a photo"; change it to "from a photo or a food table" in all five ARBs.

## 3. Work per PR

New code lives in `lib/features/food_search/`. It may import `estimate/domain`, `estimate/presentation/range_format.dart` and `meal_log/presentation/meal_log_controller.dart`; only `core/router.dart` and Settings (sources list) import it.

### PR 1: table, search, screen
- `.gitattributes`: `*.tsv text eol=lf` (otherwise Windows checkouts break the byte-for-byte checks).
- `tool/foods/README.md`, `build.dart` (arguments, file I/O), `csv.dart`, `usda_source.dart` (pure functions).
- `assets/foods/usda.tsv`; `pubspec.yaml`: add `assets/foods/` (an asset, not a dependency).
- `domain/`: `food_row.dart`, `food_source.dart`, `food_text.dart`, `food_search.dart`, `food_meal.dart`.
- `data/food_table_loader.dart`: the only file naming `assets/foods/`; parses inside `runKillable`.
- `presentation/`: `food_search_providers.dart`, `food_search_screen.dart`, `food_portion_sheet.dart`.
- `estimate/domain/meal_estimate.dart`: enum value, `toJson`. `core/router.dart`: route. `home_screen.dart` `HomeScreen.build`: button. `settings_screen.dart`: sources tile and dialog.
- All five ARBs, really translated (`l10n_translated_test.dart` rejects copies of English), then `flutter gen-l10n`. Keys: `foodSearchTitle`, `foodSearchHint`, `foodSearchNoResult`, `foodSearchMore`, `foodSearchLoadError`, `foodSearchLanguageNote`, `foodNameEnglish`, `foodNamePortuguese`, `foodAmount`, `foodGramsRange` ("Enter a number from 1 to {max}"), `foodUnitTypical` and one per other unit, `foodSourcesTitle`, `foodSourcesNote`.
- `test/architecture_test.dart`, `test/responsible_design_test.dart` (add `food_search` to the colour check), `docs/store/data_safety.md`, `TASKS.md` (split the item into these four PRs).

### PR 2: TACO and names
- `tool/foods/taco_source.dart`, `names.tsv`; merge step in `build.dart`; README.
- `assets/foods/taco.tsv`, rebuilt `usda.tsv`; `kFoodSources` entry; `TASKS.md` (tick, native review item).

### PR 3: recipe pipeline, all pending
- `tool/foods/dishes.tsv` (`id en vi id es pt approval`), `recipes.tsv` (`dish ingredient low_g high_g note`), `ingredients.tsv` (generated snapshot: only the USDA / SR rows used; ids `u<food code>` or `s<NDB number>`), `sr_source.dart`, `dish_compiler.dart`.
- `assets/foods/dishes.tsv` (header only while all are pending), `kFoodSources` entry.
- `docs/foods/dish-review.md` (generated). Not under `docs/pipeline/`: CI skips that folder, and a test reads this file.
- `foodSourceCalculated` in the five ARBs. `TASKS.md`: `[manual]` review item.

### PR 4: switch on approved dishes
- `dishes.tsv` approvals, any corrected recipe lines, rebuilt asset and sheet, `TASKS.md` tick. No Dart changes.

## 4. The calculated dishes (PR 3)

**Recipe rules.** One adult serving as sold at a stall or cooked at home.
- Amounts are weights **as eaten**, using cooked ingredients (cooked rice, cooked noodles, grilled pork). This avoids yield and moisture factors, the least certain part of recipe calculation. Use a raw or dry ingredient (flour, sugar) only when no cooked form exists, plus a `water` line (0 kcal) for what it takes up. Sticky rice is also used raw with water: USDA's cooked row is far wetter than steamed xôi.
- Added fat is its own line (frying oil absorbed, coconut milk), sugar too. Two exceptions: fried tofu uses USDA's deep-fried row, which includes its oil, and the fat of a meat cut stays in the meat's row.
- Coconut milk that is cooked down loses water, not fat: those dishes use a coconut cream row. Where the cream itself still cooks dry (rendang), a negative `water` line takes that weight out of the serving and changes nothing else.
- A dish with pork names it in `id`; one with shrimp or crab names it in `id`, `es` and `pt` (shrimp crackers on the side and oyster sauce are exempt). A recipe line that stands in for shrimp paste says "(có tôm)", and that dish names shrimp in all five languages.
- Where USDA has no row for an ingredient, the closest one stands in and the note says so (young jackfruit: cooked artichoke; chả lụa: regular sliced ham).
- Broth is a line: the low end is half drunk, the high end all. Dips are 0 to a full dish.
- `low_g`-`high_g` is the normal spread between cooks, not the extreme. `note` gives the reason in a few words. Never copy amounts or values from the Vietnamese or Indonesian official tables (no permission yet).

**Range.** Serving low = sum of (low grams x value); high likewise. Serving weight = sum of the middle weights; it becomes `typ`. Values are stored per 100 g as `low-high`. `foodMeal()` then applies `widened()`, so **no dish is ever narrower than +-20%**. The compiler fails if high / low is over 2.5 (too vague to help) or kcal per 100 g is outside 20-600.

**Not released until reviewed: enforced by the build.** `approval` is `pending` or `<reviewer> <yyyy-mm-dd> <hash>`. The hash is FNV-1a 32-bit over the dish's names, recipe lines, ingredient values and the computed row, and is printed on the sheet. The tool writes only approved dishes to the asset. Editing an approved recipe changes the hash, which makes it pending again and drops it. CI rebuilds and compares, so a hand edit of the asset fails too. No runtime flag exists that a release could get wrong. Rejected: *a "not reviewed" badge in the app* (still shows users unchecked numbers).

**Review sheet.** Five groups of 10. Per dish, narrow enough for a phone and without tables: local and English name, then the name in vi / id / es / pt; serving weight; kcal and macro ranges exactly as the app shows them (via `foodMeal`); ingredient bullets `name, low-high g (reason)`; hash. An answers in the PR or chat, e.g. "c001-c010 ok; c004 more oil"; the lead records it. The sheet asks: is the serving typical? is anything missing? is the oil or sugar believable?

**Names.** A dish with pork says "babi" in its Indonesian name (tested); this says nothing about whether other dishes are halal. A dish usually eaten with rice, bread or rice cake that the recipe leaves out says so in all five languages ("chưa gồm cơm", "tanpa nasi"), tested.

**The 50 dishes** (ids in this order):
- **Vietnam, c001-c027:** bánh mì thịt, bánh mì trứng, bún chả, bún bò Huế, bún riêu, bún thịt nướng, bún đậu mắm tôm, mì Quảng, hủ tiếu, bánh canh cua, cơm tấm sườn bì chả, cơm gà, xôi xéo, gỏi cuốn, chả giò / nem rán, bánh xèo, bánh cuốn, bánh chưng, canh chua cá, cá kho tộ, thịt kho trứng, rau muống xào tỏi, đậu hũ sốt cà chua, bò kho, bò lúc lắc, chè đậu xanh, cà phê sữa đá.
- **Indonesia, c028-c050:** nasi goreng, mie goreng, nasi uduk, bubur ayam, rendang sapi, sate ayam (with peanut sauce), gado-gado, pecel, ketoprak, bakso, soto ayam, rawon, gudeg, opor ayam, ayam goreng, ayam geprek, sayur lodeh, tempe goreng, tahu goreng, perkedel kentang, bakwan sayur, martabak telur, siomay.

## 5. Acceptance criteria and tests

| PR | Criterion | Test |
|---|---|---|
| 1 | Tool is deterministic; the filter, name and portion rules hold | `test/tool/foods/usda_source_test.dart` › same input same bytes; baby / ingredient rows dropped; name clash keeps lower code; "Quantity not specified" becomes `typ` |
| 1 | Bad input stops the build | same file › one case per failure in 2.3 that applies to USDA |
| 1 | Asset valid, inside budget, every portion usable | `test/features/food_search/data/food_assets_test.dart` › every row parses; counts equal `#rows`; ids unique; size; every portion <= `maxGramsFor`; 10 golden USDA rows |
| 1 | Folding | `domain/food_text_test.dart` › "Phở", "PHO", NFD "phở" to `pho`; "Đậu" to `dau`; `ção` to `cao` |
| 1 | Match and ranking | `domain/food_search_test.dart` › one case per ranking rule; all words must match one name; 1 character gives nothing; cap 50 |
| 1 | Ranges always >= +-20%, storable | `domain/food_meal_test.dart` › **every asset row** at 1 g, 100 g and `maxGramsFor`: width >= +-20% unless zero, inside bounds, equal after `toJson` / `fromJson` |
| 1 | New source value is safe | `meal_estimate_test.dart` › `foodTable` survives save, edit and favourite; unknown value still reads as photo; photo meals still write no `source` |
| 1 | Whole flow; no scan used | `presentation/food_search_flow_test.dart` › Home, search, chip, save, entry on Home with "Estimate"; scan counter unchanged; estimator fake never called |
| 1 | No result and load error lead to manual entry | same file › both states open `/manual` |
| 1 | Hide-numbers | same file › no kcal and no gram amount on screen, saving works |
| 1 | Large text, narrow phone | same file › text scale 2.0 at 320 px, no overflow (screen, sheet, Home) |
| 1 | Sources shown | `settings_screen_test.dart` › dialog lists exactly the `kFoodSources` that have rows |
| 1 | Boundaries | `architecture_test.dart` › only the loader names `assets/foods/` and calls the parser, inside `runKillable`; `food_search` imports no estimator, scan counter or HTTP; no other `lib/` file spells `/foods` except router and Home |
| 2 | TACO is complete and aligned | `test/tool/foods/taco_source_test.dart` › small text fixture incl. `Tr`, `NA`, `*`, footnote digit, missing water column, vitamin line; swapped numbers fail. `food_assets_test.dart` › 592 rows, the golden rows of 2.3 |
| 2 | Names | `food_assets_test.dart` › all 145 ids exist and have four non-empty names; `food_search_test.dart` › "tao" finds apple in vi, "nasi putih" rice in id |
| 2 | Language honesty | `food_search_flow_test.dart` › note shown in vi, not in en; "English" tag on an unnamed food |
| 3 | Pending never ships; edits cancel approval | `test/tool/foods/dish_compiler_test.dart` › pending absent; changed line drops an approved dish; asset ids are a subset of approved ids |
| 3 | Committed files match the recipes | same file › rebuilding from committed TSVs equals the asset and the sheet byte for byte |
| 3 | Range rules | same file › worked example by hand; ratio over 2.5 fails; unknown ingredient fails; all 50 dishes >= +-20% |
| 4 | Approved dishes are found | `food_search_flow_test.dart` › "banh mi" (vi) and "nasi goreng" (id) come first and show the "calculated" source |

**On a phone after merge, easiest to miss first:** (1) an old photo meal and a manual meal still open and show the right chip; (2) scans left unchanged after saving a food; (3) hide-numbers: search, sheet, saved entry; (4) Vietnamese keyboard (Telex): "bò" and "bo" while still composing; (5) on the cheapest phone, screen opens in under 1 s and typing does not stutter; (6) dark theme, largest font, four Home buttons; (7) flight mode.

## 6. Risks

- **TACO name on the wrong numbers.** Machine checks cannot see it; only the 30-row eye check does. A different `pdftotext` version or mode may shuffle rows again, so the README pins both.
- **Double effect of width.** The user may know the weight exactly and still see +-20%. Intended (AGENTS: never exact).
- **US foods for Asian users.** "Congee" or "Soup, pho" follow US recipes. The source line makes that visible; the dishes help.
- **Dish review may stall**: 50 dishes is an hour or two for a person. PR 4 may ship any approved part, repeatedly.
- **Home gets longer.** Existing Home tests that tap a button below the new one may need `ensureVisible`.
- **PR 1 diff** contains 5,212 generated lines. Review the tool and the tests; the PR says how to rebuild and compare.

## 7. Decisions for An

| # | Decision | Recommended default | Blocks |
|---|---|---|---|
| D1 | TACO allows full or partial reproduction if cited, but does **not** mention commercial use or changed formats. Ship it in a paid app? | Yes, with the citation; An also emails NEPA (taco@unicamp.br) for a written OK. If they refuse, delete one file and one list entry. **Decided by An on 2026-12-23 (chat): ship with the citation and NEPA will be asked for a written confirmation** | Nothing (decided) |
| D2 | Who checks the 50 dishes | Someone who knows nutrition and cooks these dishes; An alone if nobody is found | **PR 4** |
| D3 | Dish list in section 4 | As listed; An may swap dishes until PR 3 opens | no |
| D4 | Free for everyone, or Pro only? | Free: it costs nothing per use and helps users whose scans ran out | no |
| D5 | Shipping machine-drafted food names before native review | Allowed in tests; review before production (same rule as other strings) | production release only |

## Appendix A: the 145 foods with translated names (PR 2)

Exact cleaned FNDDS names. The build resolves each to its id and fails if one is missing or not unique.

Rice, white, cooked; Rice, brown, cooked; Rice, white, cooked, glutinous; Congee; Rice noodles, cooked; Bread, white; Bread, whole wheat; Bread, French or Vienna; Roll; Croissant; Tortilla, corn; Tortilla, flour; Oatmeal, regular or quick, made with water, no added fat; Pasta, cooked; Noodles, cooked; Potato, boiled, from fresh, peel not eaten, no added fat; Potato, baked; Potato, mashed; Potato, french fries; Potato chips; Sweet potato, boiled, no added fat; Cassava, cooked; Taro, cooked; Corn, fresh, cooked, no added fat; Popcorn; Egg, whole, boiled or poached; Egg, whole, fried; Egg omelet or scrambled egg; Duck egg, cooked; Chicken; Chicken breast, skin not eaten; Chicken thigh, skin eaten; Chicken wing; Chicken, ground; Chicken nuggets; Duck, cooked, skin eaten; Beef; Beef, ground; Beef, steak; Pork; Pork, ground; Pork, chop; Pork, belly; Ribs; Ham; Bacon, cooked; Sausage; Hot dog sandwich, on white bun; Liver, beef; Liver, chicken; Fish, baked or broiled; Fish, fried; Fish, salmon, baked or broiled; Fish, tilapia, baked or broiled; Fish, catfish, baked or broiled; Fish, mackerel; Shrimp, steamed or boiled; Shrimp, fried; Crab; Soybean curd; Soybean curd, deep fried; Beans, from dried, no added fat; Black beans, from dried, no added fat; Mung beans, cooked; Lentils, from dried, no added fat; Chickpeas, from dried, no added fat; Peanuts; Cashews; Almonds; Peanut butter; Milk; Milk, whole; Milk, condensed, sweetened; Soy milk, sweetened; Yogurt; Cheese; Butter; Ice cream; Banana, raw; Apple, raw; Orange, raw; Mango, raw; Papaya, raw; Pineapple, raw; Watermelon, raw; Grapes, raw; Strawberries, raw; Guava, raw; Lychee; Avocado, raw; Coconut, fresh; Pear, raw; Peach, raw; Tomatoes, raw; Cucumber, raw; Carrots, raw; Carrots, fresh, cooked, no added fat; Broccoli, fresh, cooked, no added fat; Spinach, fresh, cooked, no added fat; Lettuce, raw; Onions, raw; Green beans, fresh, cooked, no added fat; Bean sprouts, raw; Mushrooms, raw; Pumpkin, cooked; Soup; Soup, pho, with meat; Soup, vegetable; Soup, wonton; Ramen bowl; Pad Thai; Rice, fried; Rice, fried, with chicken; Chicken curry; Bao bun; Sushi; Pizza rolls; Hamburger; Cheeseburger; Sandwich; Taco; Burrito; Tamale; Ceviche; Coffee; Tea, bubble; Orange juice, 100%; Coconut water, unsweetened; Coconut milk, used in cooking; Soft drink, cola; Beer; Wine, red; Sugar; Honey; Vegetable oil; Olive oil; Fish sauce; Soy sauce; Ketchup; Chocolate candy; Cookie; Cake or cupcake; Flan; Churros; Water
