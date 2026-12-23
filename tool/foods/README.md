# Food tables

`assets/foods/*.tsv` are generated. Do not edit them by hand: change the tool or
the input and rebuild. The row format is in
`lib/features/food_search/domain/food_row.dart`; the citations are in
`lib/features/food_search/domain/food_source.dart`.

## Building

Both tables are built together, from the repository root:

```sh
dart run tool/foods/build.dart --usda <folder holding food.csv> --taco <TACO text file>
flutter test test/tool test/features/food_search
```

The output has no timestamps: the same input gives the same bytes, so
`git diff --stat assets/foods` after a rebuild shows nothing. The raw files stay
out of git. CI has none of them, so it checks the committed assets (format,
count, golden rows, names, size) and does not rebuild them.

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

`names.tsv` gives 144 common USDA foods a name in vi, id, es and pt (Appendix A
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
