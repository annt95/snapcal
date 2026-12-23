/// Where the food tables come from: the one list behind the loader, the build
/// tool, the portion sheet and the Settings citations. Citations are proper
/// names and are not translated.
library;

class FoodSource {
  const FoodSource({
    required this.prefix,
    required this.file,
    required this.shortCitation,
    required this.citation,
  });

  /// First letter of every row id from this source.
  final String prefix;

  /// File name in the food assets folder; only the loader knows the folder.
  final String file;
  final String shortCitation;
  final String citation;
}

const kUsdaSource = FoodSource(
  prefix: 'u',
  file: 'usda.tsv',
  shortCitation: 'USDA FNDDS 2021-2023',
  citation:
      'U.S. Department of Agriculture, Agricultural Research Service. '
      'FoodData Central: Food and Nutrient Database for Dietary Studies '
      '2021-2023, released 2024-10-31. fdc.nal.usda.gov. CC0 1.0.',
);

const List<FoodSource> kFoodSources = [kUsdaSource];

/// The source of a row, by its id prefix.
FoodSource sourceOfFood(String id) =>
    kFoodSources.firstWhere((s) => id.startsWith(s.prefix));
