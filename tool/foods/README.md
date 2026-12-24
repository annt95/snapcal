# Food tables

`assets/foods/*.tsv` are generated. Do not edit them by hand: change the tool or
the input and rebuild. The row format is in
`lib/features/food_search/domain/food_row.dart`; the citations are in
`lib/features/food_search/domain/food_source.dart`.

## Building

Everything is built together, from the repository root:

```sh
dart run tool/foods/build.dart --usda <folder holding food.csv> --taco <TACO text file> --sr <SR Legacy folder>
flutter test test/tool test/features/food_search
```

Without `--sr`, the SR Legacy ingredient values already in `ingredients.tsv` are
kept. After editing only dishes or recipes, no raw file is needed:

```sh
dart run tool/foods/build.dart --dishes-only
```

The output has no timestamps: the same input gives the same bytes, so
`git diff --stat assets/foods` after a rebuild shows nothing. The raw files stay
out of git. CI has none of them, so it checks the committed USDA and TACO assets
(format, count, golden rows, names, size) and does not rebuild them. It does
rebuild `dishes.tsv`, the review sheet and `ingredients.tsv`, and compares.

## usda.tsv

USDA FoodData Central, Food and Nutrient Database for Dietary Studies (FNDDS)
2021-2023, CSV download. Licence: CC0 1.0.

- URL: <https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_survey_food_csv_2024-10-31.zip>
- Release date: 2024-10-31
- SHA-256: `5ccc25ec2777a8982fbb61378a42f415316173eb11e48c9a8ba4cb19f5a4f29c`

Check the download with `sha256sum`, then unpack it anywhere outside the
repository.

The build fails, and writes nothing, on a missing column, a duplicate or badly
formed food code, a negative or impossible value, more than 120 foods whose
energy is far from 4P + 9F + 4C, or a number of kept foods other than the one in
`usda_source.dart`.

Left out: foods without all of energy, protein, fat and carbohydrate; baby
food, formula and human milk; foods listed "as ingredient" or "for use with /
on" something else. ", NFS", ", NS as to ...", " or NFS", calorie figures, double spaces,
spaces before a comma and trailing commas are removed from names, and the build fails if one is left;
on a clash the lower food code is kept. Only the portions in `FoodUnit` are kept.

## Translated names

`names.tsv` gives 145 common USDA foods a name in vi, id, es and pt (Appendix A
of the plan). The names are machine-drafted and not reviewed by native
speakers. Its `en` column must be the table's name for that id, or the build
fails.

## taco.tsv

Tabela Brasileira de Composição de Alimentos (TACO), 4th edition, 2011, NEPA -
UNICAMP. Reproduction is allowed when the source is cited; commercial use is not
mentioned, and NEPA will be asked to confirm it.

- Publisher: <https://nepa.unicamp.br/categoria/taco/>
- File used (copy hosted by the Brazilian Federal Council of Nutritionists):
  <https://cfn.org.br/wp-content/uploads/2017/03/taco_4_edicao_ampliada_e_revisada.pdf>
- SHA-256: `2002aec5615b5b1395aaa8fa675635bbb7f712c33f278af5e332f1cac8f108c8`

Extract the text with Xpdf 4.06, in `-table` mode. Other modes and versions can
move numbers to another food (`-layout` does):

```sh
pdftotext -table -enc UTF-8 taco_4_edicao_ampliada_e_revisada.pdf taco_table.txt
```

Of the 597 foods in Table 1, numbers 450, 457, 458 and 591 have no energy or
macros and are left out. `Tr` and `NA` are 0. The build fails on a lost number,
an unknown token, kJ that does not match kcal, or energy far from the macros
(472 and 474 are alcohol, 513 is baking powder). Number 23, an infant porridge
cereal, is left out too: the app is for adults. A comma glued to the next word
gets its space back.

The checks show that the numbers of a row belong together, not that they belong
to the name. After any change to the extraction, compare rows with the PDF; the
golden rows in `food_assets_test.dart` are the ones compared so far.

To take TACO out: remove `kTacoSource` from `kFoodSources` and delete
`assets/foods/taco.tsv`.

## dishes.tsv (calculated dishes)

50 Vietnamese and Indonesian dishes calculated from our own recipes. They are
estimates, and none reaches the app before a person has reviewed it.

- `dishes.tsv`: id, names (vi / id / es / pt are machine-drafted) and approval.
  A dish with pork says so in its `id` name, one with shrimp or crab in `id`,
  `es` and `pt` (shrimp crackers on the side and oyster sauce are exempt); a
  line standing in for shrimp paste says `(có tôm)`, and that dish names shrimp
  in all five languages. A dish usually eaten with rice,
  bread or rice cake that the recipe leaves out says so in every language.
- `recipes.tsv`: dish, ingredient, low and high grams as eaten, and a short
  reason in Vietnamese. A reason starting with `CHƯA CHẮC` puts the dish on the
  sheet's "least sure" list. Amounts are our own judgement: never copy amounts or
  values from the Vietnamese or Indonesian official tables or from a website.
  Only tap water (`u94000100`) may be negative: water that cooks off lowers the
  serving weight and nothing else.
- `ingredients.tsv`: generated, only the USDA (`u` + food code) and SR Legacy
  (`s` + NDB number) rows the recipes use. A new ingredient needs a full build
  (and `--sr` for an SR Legacy one).
- `docs/foods/dish-review.md`: generated, the sheet the reviewer reads.

### Approving a dish

Only after the reviewer has said yes to that dish:

1. In `dishes.tsv`, replace its `pending` with `<reviewer> <yyyy-mm-dd> <code>`,
   where `<code>` is the "Mã duyệt" printed under the dish on the sheet, for
   example `An 2027-01-05 1a2b3c4d`.
2. Run `dart run tool/foods/build.dart --dishes-only` and commit the changed
   files.

The code covers the names, the recipe lines, the ingredient values and the row
computed from them: after any change to one of them, or to the calculation of
the stored values, the dish is pending again and leaves the app. To correct a
recipe, edit it first, rebuild, show the new sheet, then approve the new code.

## SR Legacy

USDA FoodData Central, SR Legacy, April 2018, CSV download. Licence: CC0 1.0.

- URL: <https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_csv_2018-04.zip>
- Release date: 2018-04
- SHA-256: `b80817294b8850530aaedf2e515c02593b1824f763a0ff356e5c2081643e6fd0`
