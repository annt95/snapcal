/// Matching and ranking of foods: the only place that decides which foods a
/// query finds and in what order.
library;

import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';
import 'package:snapcal/features/food_search/domain/food_text.dart';

const int kMinQueryLength = 2;
const int kMaxResults = 50;

/// Text in parentheses: another name or a detail of the food.
final _aside = RegExp(r'\s*\(([^)]*)\)');

/// What a calculated dish's name says it leaves out ("tanpa nasi"). Searching
/// it would find the dish for the very food it does not hold.
final _leftOut = RegExp(
  r'\s*\((?:chưa gồm|tanpa|without|sin|sem)\b[^)]*\)|,\s*without\b.*$',
);

/// The same wording in a query, to the end of it: a dish's displayed name is
/// typed with or without the parentheses, and Vietnamese also without marks.
final _askedWithout = RegExp(
  r'(?:^|[\s(,])(?:chưa gồm|chua gom|tanpa|without|sin|sem)(?=$|[\s)]).*$',
);

/// [words] as whole-name comparison sees them.
String _whole(List<_Word> words) => words.map((w) => w.text).join(' ');

/// One name of a food, pre-split so a query does not fold 5,000 names again.
class _IndexedName {
  factory _IndexedName(String language, String name, {required bool dish}) {
    // Most names have neither, and thousands are indexed on load.
    final cut = dish && (name.contains('(') || name.contains(', without'))
        ? [for (final m in _leftOut.allMatches(name)) m[0]!].join(' ')
        : '';
    final text = cut.isEmpty ? name : name.replaceAll(_leftOut, '');
    final folded = _words(foldText(text));
    return _IndexedName._(
      language,
      name.length,
      _words(text.toLowerCase()),
      folded,
      // Also without the parentheses, and a table food is called what they say
      // too ("Gà (thịt gà)"); a dish only by its whole name.
      {
        _whole(folded),
        if (text.contains('(')) ...[
          _whole(_words(foldText(text.replaceAll(_aside, '')))),
          if (!dish)
            for (final m in _aside.allMatches(text))
              _whole(_words(foldText(m[1]!))),
        ],
      },
      cut.isEmpty ? const [] : _words(foldText(cut)),
      // English puts the noun last: "Green peas, raw" is peas, "Pea salad"
      // is not.
      language == 'en'
          ? _words(foldText(text.split(',').first)).lastOrNull?.singular
          : null,
    );
  }

  _IndexedName._(
    this.language,
    this.length,
    this.accented,
    this.folded,
    this.wholes,
    this.leftOut,
    this.head,
  );

  final String language;
  final int length;

  /// What a query can be to ask for this name in full.
  final Set<String> wholes;

  /// The wording of what a dish leaves out; it is in none of the above.
  final List<_Word> leftOut;
  final List<_Word> accented;
  final List<_Word> folded;

  /// The noun before the first comma of an English name.
  final String? head;
}

class IndexedFood {
  IndexedFood(this.row) : _dish = row.id.startsWith(kDishSource.prefix) {
    _names = [
      for (final e in row.names.entries)
        _IndexedName(e.key, e.value, dish: _dish),
    ];
  }

  final FoodRow row;
  final bool _dish;
  late final List<_IndexedName> _names;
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

/// The form a word and its plural share, for English names. Not always a real
/// word: "cookie" and "cookies" both give "cooky", as "strawberries" gives
/// "strawberry". Short words are left alone ("gas", "pie").
String singular(String word) {
  if (word.length < 4) return word;
  String cut(int letters) => word.substring(0, word.length - letters);
  if (word.length > 4 && word.endsWith('ies')) return '${cut(3)}y';
  if (word.length > 4 && word.endsWith('ie')) return '${cut(2)}y';
  if (_plusEs.hasMatch(word)) return cut(2);
  // "hummus", "swiss" and the like are not plurals.
  return word.endsWith('s') && !_notPlural.hasMatch(word) ? cut(1) : word;
}

final _plusEs = RegExp(r'(ch|sh|ss|x|o)es$');
final _notPlural = RegExp(r'(ss|us|is)$');

/// A word with its [singular], worked out once for names and query alike.
typedef _Word = ({String text, String singular});

List<_Word> _words(String text) => [
  for (final w in splitWords(text)) (text: w, singular: singular(w)),
];

/// As typed, or the same word in the other number.
bool _matches(_Word query, _Word word) =>
    word.text.startsWith(query.text) || word.singular == query.singular;

// The singular alone keeps the food while a plural is typed or names only the
// singular ("strawberries": "Strawberry milk").
bool _starts(_Word query, _Word word) =>
    _matches(query, word) || word.text.startsWith(query.singular);

bool _prefixes(List<_Word> query, List<_Word> words) =>
    query.every((q) => words.any((w) => _starts(q, w)));

/// Whether [words] begins with the query, word after word.
bool _opens(List<_Word> query, List<_Word> words) {
  if (words.length < query.length) return false;
  for (var i = 0; i < query.length; i++) {
    if (!_starts(query[i], words[i])) return false;
  }
  return true;
}

/// Lower sorts first; compared position by position.
List<int> _rank(
  _IndexedName name,
  List<_Word> folded,
  List<_Word>? accented,
  String language, {
  required bool dish,
}) {
  final full = name.wholes.contains(_whole(folded));
  return [
    name.language == language ? 0 : 1,
    // Only a query typed with diacritics asks for them: it puts "bơ" before
    // "bò".
    accented != null && _prefixes(accented, name.accented) ? 0 : 1,
    // The singular alone also starts other words ("peas": "peach"), which must
    // not pass foods holding the word itself.
    folded.every((q) => name.folded.any((w) => _matches(q, w))) ? 0 : 1,
    name.head == folded.last.singular ? 0 : 1,
    full ? 0 : 1,
    _starts(folded.first, name.folded.first) ? 0 : 1,
    folded.every((q) => name.folded.any((w) => w.singular == q.singular))
        ? 0
        : 1,
    _opens(folded, name.folded) ? 0 : 1,
    // On a tie a table food comes before a calculated dish, unless the dish was
    // asked for by its full name.
    !dish
        ? 1
        : full
        ? 0
        : 2,
    name.length,
  ];
}

int _compare(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return a[i] - b[i];
  }
  return 0;
}

/// The words of a lower-case query; `accented` when it has diacritics.
({List<_Word> folded, List<_Word>? accented}) _query(String lower) {
  final folded = foldText(lower);
  return (
    folded: _words(folded),
    accented: folded == lower ? null : _words(lower),
  );
}

/// The best [kMaxResults] foods for [query]; `more` when there were others.
/// Every query word must start some word of one and the same name.
({List<FoodRow> foods, bool more}) searchFoods(
  List<IndexedFood> foods,
  String query,
  String language,
) {
  if (!isSearchable(query)) {
    return (foods: const [], more: false);
  }
  final lower = composeVietnamese(query.toLowerCase());
  final asked = _query(lower);
  // "rendang sapi tanpa nasi": the dish is what comes before the wording.
  final wording = _askedWithout.firstMatch(lower);
  final before = wording == null ? null : lower.substring(0, wording.start);
  final shortened = before != null && isSearchable(before)
      ? _query(before)
      : null;
  final without = shortened == null
      ? const <_Word>[]
      : _words(foldText(wording![0]!));
  final hits = <(List<int>, FoodRow)>[];
  for (final food in foods) {
    List<int>? best;
    for (final name in food._names) {
      // Only for the dish that leaves out what was typed: "tanpa santan" must
      // not find a dish that says "tanpa nasi" and holds coconut milk.
      final use =
          shortened != null &&
              name.leftOut.isNotEmpty &&
              _prefixes(without, name.leftOut)
          ? shortened
          : asked;
      if (!_prefixes(use.folded, name.folded)) continue;
      final rank = _rank(
        name,
        use.folded,
        use.accented,
        language,
        dish: food._dish,
      );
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
