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

/// UTF-8 byte order mark: lets Excel open the file as UTF-8, so Vietnamese,
/// Indonesian, Spanish and Portuguese dish names keep their accents.
const String kUtf8Bom = '\uFEFF';

/// The meal log as CSV (RFC 4180): one row per item, CRLF line ends, a header
/// row, entries ordered by time eaten (then id, so the order is stable).
///
/// [fromDateKey] and [toDateKey] (`yyyy-MM-dd`, inclusive) limit the export to
/// those local calendar days; leave them out for everything. [header] replaces
/// the header row (e.g. with translated column names) and must have exactly
/// [kMealLogCsvColumns]`.length` cells. [withBom] adds [kUtf8Bom] in front.
///
/// Pure Dart: the caller writes the text to a file and hands it to the share
/// sheet / system file picker (a later task).
String encodeMealLogCsv(
  Iterable<MealEntry> entries, {
  String? fromDateKey,
  String? toDateKey,
  List<String>? header,
  bool withBom = true,
}) {
  final head = header ?? kMealLogCsvColumns;
  if (head.length != kMealLogCsvColumns.length) {
    throw ArgumentError.value(
      header,
      'header',
      'needs ${kMealLogCsvColumns.length} cells',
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
    for (final item in entry.meal.items) {
      _writeRow(out, [
        entry.dateKey,
        entry.eatenAt.toUtc().toIso8601String(),
        entry.id,
        entry.meal.confidence.name,
        item.name,
        csvNumber(item.portion),
        ..._pair(item.grams),
        ..._pair(item.kcal),
        ..._pair(item.protein),
        ..._pair(item.carbs),
        ..._pair(item.fat),
      ]);
    }
  }
  return out.toString();
}

int _byTimeThenId(MealEntry a, MealEntry b) {
  final t = a.eatenAt.compareTo(b.eatenAt);
  return t != 0 ? t : a.id.compareTo(b.id);
}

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

/// Characters that make a spreadsheet read a cell as a formula.
const _formulaStarts = {'=', '+', '-', '@', '\t', '\r'};

/// One CSV cell. A cell that starts like a formula gets a leading `'`, so a
/// dish named `=HYPERLINK(...)` stays text in Excel / Sheets (CSV injection).
/// A cell with a comma, quote or line break is quoted, quotes doubled.
String csvCell(String value) {
  var v = value;
  if (v.isNotEmpty && _formulaStarts.contains(v[0])) v = "'$v";
  if (v.contains(RegExp('[",\r\n]'))) {
    v = '"${v.replaceAll('"', '""')}"';
  }
  return v;
}
