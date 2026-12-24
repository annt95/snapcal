import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';

/// Column keys of the meal-log CSV, in order. Machine-readable on purpose: a
/// spreadsheet or script can rely on them in every app language. Every amount
/// is a low / high pair, because every amount is an estimate (AGENTS.md
/// "Always an estimate"): the export never shows one exact number.
const List<String> kMealLogCsvColumns = [
  'date',
  'eaten_at_utc',
  'meal_id',
  'confidence',
  'estimated_from',
  'item',
  'portion',
  'grams_est_low',
  'grams_est_high',
  'kcal_est_low',
  'kcal_est_high',
  'protein_g_est_low',
  'protein_g_est_high',
  'carbs_g_est_low',
  'carbs_g_est_high',
  'fat_g_est_low',
  'fat_g_est_high',
];

/// The columns before the first figure: the whole row when the user hides
/// calorie numbers.
final List<String> kMealLogCsvTextColumns = kMealLogCsvColumns.sublist(
  0,
  kMealLogCsvColumns.indexOf('portion'),
);

/// UTF-8 byte order mark: lets Excel open the file as UTF-8, so Vietnamese,
/// Indonesian, Spanish and Portuguese dish names keep their accents.
const String kUtf8Bom = '\uFEFF';

/// The meal log as CSV (RFC 4180): one row per item, CRLF line ends, a header
/// row, entries ordered by time eaten (then id, so the order is stable).
///
/// [fromDateKey] and [toDateKey] (`yyyy-MM-dd`, inclusive) limit the export to
/// those local calendar days; leave them out for everything. [header] replaces
/// the header row (e.g. with translated column names) and must have exactly as
/// many cells as the columns written. [withAmounts] false writes only
/// [kMealLogCsvTextColumns], for a user who hides calorie numbers. [withBom]
/// adds [kUtf8Bom] in front.
///
/// What nobody estimated is an empty cell: a manual meal has no weight and
/// stores a macro left out as zero, and only a scan has a real confidence (the
/// other meals store a placeholder).
///
/// Pure Dart: the caller hands the text to the system "save as" screen.
String encodeMealLogCsv(
  Iterable<MealEntry> entries, {
  String? fromDateKey,
  String? toDateKey,
  List<String>? header,
  bool withAmounts = true,
  bool withBom = true,
}) {
  final columns = withAmounts ? kMealLogCsvColumns : kMealLogCsvTextColumns;
  final head = header ?? columns;
  if (head.length != columns.length) {
    throw ArgumentError.value(
      header,
      'header',
      'needs ${columns.length} cells',
    );
  }
  bool inRange(String day) =>
      (fromDateKey == null || day.compareTo(fromDateKey) >= 0) &&
      (toDateKey == null || day.compareTo(toDateKey) <= 0);
  final selected = entries.where((e) => inRange(e.dateKey)).toList();
  selected.sort(_byTimeThenId);

  final out = StringBuffer();
  if (withBom) out.write(kUtf8Bom);
  _writeRow(out, head);
  for (final entry in selected) {
    final manual = entry.meal.isManual;
    final scanned = entry.meal.source == MealSource.photo;
    // As on the meal screen: a manual meal shows no zero weight or macro.
    List<String> optional(NutrientRange r) =>
        manual && r.high == 0 ? const ['', ''] : _pair(r);
    for (final item in entry.meal.items) {
      _writeRow(out, [
        entry.dateKey,
        entry.eatenAt.toUtc().toIso8601String(),
        entry.id,
        scanned ? entry.meal.confidence.name : '',
        _sourceCode(entry.meal.source),
        item.name,
        if (withAmounts) ...[
          csvNumber(item.portion),
          ...optional(item.grams),
          ..._pair(item.kcal),
          ...optional(item.protein),
          ...optional(item.carbs),
          ...optional(item.fat),
        ],
      ]);
    }
  }
  return out.toString();
}

int _byTimeThenId(MealEntry a, MealEntry b) {
  final t = a.eatenAt.compareTo(b.eatenAt);
  return t != 0 ? t : a.id.compareTo(b.id);
}

/// Fixed codes, so renaming an enum value never changes exported files.
String _sourceCode(MealSource source) => switch (source) {
  MealSource.photo => 'scan',
  MealSource.manual => 'typed',
  MealSource.foodTable => 'food_table',
};

List<String> _pair(NutrientRange r) => [csvNumber(r.low), csvNumber(r.high)];

void _writeRow(StringBuffer out, List<String> cells) {
  out.write('${cells.map(csvCell).join(',')}\r\n');
}

/// A number with a `.` decimal point whatever the device locale, no trailing
/// zeros, at most two decimals: `450`, `0.75`, `12.5`.
String csvNumber(double value) {
  if (!value.isFinite) return '';
  if (value == value.roundToDouble()) return value.round().toString();
  var s = value.toStringAsFixed(2);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  return s.endsWith('.') ? s.substring(0, s.length - 1) : s;
}

/// Characters that make a spreadsheet read a cell as a formula, with the
/// full-width forms some of them accept too.
const _formulaStarts = {
  '=',
  '+',
  '-',
  '@',
  '\t',
  '\r',
  '\uFF1D',
  '\uFF0B',
  '\uFF0D',
  '\uFF20',
};

/// Excel splits on `;` in many regions, so what follows one can become a cell
/// of its own.
final _formulaAfterSemicolon = RegExp(
  ';(?=\\s*[=+\\-@\uFF1D\uFF0B\uFF0D\uFF20])',
);

/// One CSV cell. A cell that starts like a formula gets a leading `'`, so a
/// dish named `=HYPERLINK(...)` stays text in Excel / Sheets (CSV injection).
/// A cell with a comma, quote or line break is quoted, quotes doubled.
String csvCell(String value) {
  var v = value;
  if (v.isNotEmpty && _formulaStarts.contains(v[0])) v = "'$v";
  v = v.replaceAll(_formulaAfterSemicolon, ";'");
  if (v.contains(RegExp('[",\r\n]'))) {
    v = '"${v.replaceAll('"', '""')}"';
  }
  return v;
}
