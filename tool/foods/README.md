# Food tables

`assets/foods/*.tsv` are generated. Do not edit them by hand: change the tool or
the input and rebuild. The row format is in
`lib/features/food_search/domain/food_row.dart`; the citations are in
`lib/features/food_search/domain/food_source.dart`.

## usda.tsv

USDA FoodData Central, Food and Nutrient Database for Dietary Studies (FNDDS)
2021-2023, CSV download. Licence: CC0 1.0.

- URL: <https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_survey_food_csv_2024-10-31.zip>
- Release date: 2024-10-31
- SHA-256: `5ccc25ec2777a8982fbb61378a42f415316173eb11e48c9a8ba4cb19f5a4f29c`

The raw files stay out of git. Unpack the zip anywhere outside the repository,
then from the repository root:

```sh
sha256sum FoodData_Central_survey_food_csv_2024-10-31.zip
dart run tool/foods/build.dart --usda <folder holding food.csv>
flutter test test/tool test/features/food_search
```

The output has no timestamps: the same input gives the same bytes, so
`git diff --stat assets/foods` after a rebuild shows nothing.

The build fails, and writes nothing, on a missing column, a duplicate or badly
formed food code, a negative or impossible value, more than 120 foods whose
energy is far from 4P + 9F + 4C, or a number of kept foods other than the one in
`usda_source.dart`.

Left out: foods without all of energy, protein, fat and carbohydrate; baby
food, formula and human milk; foods listed "as ingredient" or "for use with /
on" something else. ", NFS", ", NS as to ...", " or NFS", calorie figures, double spaces,
spaces before a comma and trailing commas are removed from names, and the build fails if one is left;
on a clash the lower food code is kept. Only the portions in `FoodUnit` are kept.

CI has no raw files, so it checks the committed asset (format, count, golden
rows, size) and does not rebuild it.
