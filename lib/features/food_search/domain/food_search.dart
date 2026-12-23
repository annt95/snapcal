/// Matching and ranking of foods: the only place that decides which foods a
/// query finds and in what order.
library;

import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_text.dart';

const int kMinQueryLength = 2;
const int kMaxResults = 50;

/// One name of a food, pre-split so a query does not fold 5,000 names again.
class _IndexedName {
  _IndexedName(this.language, String name)
    : length = name.length,
      accented = splitWords(name.toLowerCase()),
      folded = splitWords(foldText(name));

  final String language;
  final int length;
  final List<String> accented;
  final List<String> folded;
}

class IndexedFood {
  IndexedFood(this.row)
    : _names = [
        for (final e in row.names.entries) _IndexedName(e.key, e.value),
      ];

  final FoodRow row;
  final List<_IndexedName> _names;
}

/// The name to show in [language]: that language, else English, else the only
/// one there is. The returned language lets the screen say which it is.
({String name, String language}) foodName(FoodRow row, String language) {
  final used = row.names.containsKey(language)
      ? language
      : row.names.containsKey('en')
      ? 'en'
      : row.names.keys.first;
  return (name: row.names[used]!, language: used);
}

/// Whether [query] is long enough to be searched at all.
bool isSearchable(String query) =>
    splitWords(foldText(query)).join().length >= kMinQueryLength;

bool _prefixes(List<String> query, List<String> words) =>
    query.every((q) => words.any((w) => w.startsWith(q)));

/// Lower sorts first; compared position by position.
List<int> _rank(
  _IndexedName name,
  List<String> folded,
  List<String>? accented,
  String language,
) => [
  name.language == language ? 0 : 1,
  // Only a query typed with diacritics asks for them: it puts "bơ" before "bò".
  accented != null && _prefixes(accented, name.accented) ? 0 : 1,
  name.folded.first.startsWith(folded.first) ? 0 : 1,
  folded.every(name.folded.contains) ? 0 : 1,
  name.length,
];

int _compare(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return a[i] - b[i];
  }
  return 0;
}

/// The best [kMaxResults] foods for [query]; `more` when there were others.
/// Every query word must start some word of one and the same name.
({List<FoodRow> foods, bool more}) searchFoods(
  List<IndexedFood> foods,
  String query,
  String language,
) {
  final lower = query.toLowerCase();
  final folded = splitWords(foldText(query));
  if (!isSearchable(query)) {
    return (foods: const [], more: false);
  }
  final accented = foldText(query) == lower ? null : splitWords(lower);
  final hits = <(List<int>, FoodRow)>[];
  for (final food in foods) {
    List<int>? best;
    for (final name in food._names) {
      if (!_prefixes(folded, name.folded)) continue;
      final rank = _rank(name, folded, accented, language);
      if (best == null || _compare(rank, best) < 0) best = rank;
    }
    if (best != null) hits.add((best, food.row));
  }
  hits.sort((a, b) {
    final order = _compare(a.$1, b.$1);
    return order != 0 ? order : a.$2.id.compareTo(b.$2.id);
  });
  return (
    foods: [for (final hit in hits.take(kMaxResults)) hit.$2],
    more: hits.length > kMaxResults,
  );
}
