import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/manual_entry.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/domain/meal_log_csv.dart';

EstimatedItem item(String name, {double portion = 1.0}) => EstimatedItem(
  name: name,
  grams: const NutrientRange(250, 350),
  kcal: const NutrientRange(450, 600),
  protein: const NutrientRange(20, 30),
  carbs: const NutrientRange(55, 70),
  fat: const NutrientRange(12.5, 18),
  portion: portion,
);

MealEntry entry(
  String id, {
  String dateKey = '2026-12-20',
  DateTime? at,
  List<EstimatedItem>? items,
  EstimateConfidence confidence = EstimateConfidence.medium,
}) {
  final t = at ?? DateTime.utc(2026, 12, 20, 12);
  return MealEntry(
    id: id,
    eatenAt: t,
    dateKey: dateKey,
    meal: MealEstimate(
      items: items ?? [item('Cơm tấm sườn')],
      confidence: confidence,
    ),
    updatedAt: t,
  );
}

/// Rows without the BOM, split on CRLF (the last element is the empty tail).
List<String> rows(String csv) {
  final body = csv.startsWith(kUtf8Bom) ? csv.substring(1) : csv;
  final parts = body.split('\r\n');
  expect(parts.last, isEmpty, reason: 'every row ends with CRLF');
  return parts.sublist(0, parts.length - 1);
}

/// The meal_id column of every data row.
List<String> ids(String csv) => [
  for (final r in rows(csv).skip(1)) r.split(',')[2],
];

void main() {
  test('an empty log is a BOM plus the header row', () {
    final csv = encodeMealLogCsv(const []);
    expect(csv, startsWith(kUtf8Bom));
    expect(rows(csv), [kMealLogCsvColumns.join(',')]);
  });

  test('withBom: false leaves the BOM out', () {
    expect(
      encodeMealLogCsv(const [], withBom: false),
      '${kMealLogCsvColumns.join(',')}\r\n',
    );
  });

  test('one row per item, every amount as a low / high pair', () {
    final items = [item('Phở bò'), item('Trà đá', portion: 0.75)];
    final csv = encodeMealLogCsv([entry('a', items: items)]);
    expect(rows(csv).skip(1).toList(), [
      '2026-12-20,2026-12-20T12:00:00.000Z,a,medium,scan,Phở bò,1,'
          '250,350,450,600,20,30,55,70,12.5,18',
      '2026-12-20,2026-12-20T12:00:00.000Z,a,medium,scan,Trà đá,0.75,'
          '250,350,450,600,20,30,55,70,12.5,18',
    ]);
  });

  test('every row has as many cells as the header', () {
    final csv = encodeMealLogCsv([
      entry('a', items: [item('x'), item('y'), item('z')]),
      entry('b', at: DateTime.utc(2026, 12, 20, 18)),
    ]);
    for (final row in rows(csv)) {
      expect(row.split(',').length, kMealLogCsvColumns.length, reason: row);
    }
  });

  test('no column is a single exact amount: amounts come in est pairs', () {
    // Everything after `item` and `portion` is an amount.
    final amountColumns = kMealLogCsvColumns.skip(7);
    expect(amountColumns, hasLength(10));
    for (final c in amountColumns) {
      expect(c, matches(RegExp(r'_est_(low|high)$')), reason: c);
    }
  });

  test('entries are ordered by time eaten, then by id', () {
    final csv = encodeMealLogCsv([
      entry('c', at: DateTime.utc(2026, 12, 21, 7), dateKey: '2026-12-21'),
      entry('b', at: DateTime.utc(2026, 12, 20, 12)),
      entry('a', at: DateTime.utc(2026, 12, 20, 12)),
    ]);
    expect(ids(csv), ['a', 'b', 'c']);
  });

  test('the date range is inclusive and uses the stored local day', () {
    final all = [
      entry('d19', dateKey: '2026-12-19', at: DateTime.utc(2026, 12, 19)),
      entry('d20', dateKey: '2026-12-20', at: DateTime.utc(2026, 12, 20)),
      entry('d21', dateKey: '2026-12-21', at: DateTime.utc(2026, 12, 21)),
      entry('d22', dateKey: '2026-12-22', at: DateTime.utc(2026, 12, 22)),
    ];
    final both = encodeMealLogCsv(
      all,
      fromDateKey: '2026-12-20',
      toDateKey: '2026-12-21',
    );
    expect(ids(both), ['d20', 'd21']);
    expect(ids(encodeMealLogCsv(all, fromDateKey: '2026-12-22')), ['d22']);
    expect(ids(encodeMealLogCsv(all, toDateKey: '2026-12-19')), ['d19']);
  });

  test('a comma or quote in a name is quoted, quotes doubled', () {
    final meal = entry('a', items: [item('Rice, fried'), item('Bún "bò"')]);
    final csv = encodeMealLogCsv([meal], withBom: false);
    expect(csv, contains(',"Rice, fried",'));
    expect(csv, contains(',"Bún ""bò""",'));
    expect(csvCell('two\nlines'), '"two\nlines"');
  });

  test('formula-like names stay text (CSV injection)', () {
    expect(csvCell('=1+1'), "'=1+1");
    expect(csvCell('+SUM(A1)'), "'+SUM(A1)");
    expect(csvCell('-2'), "'-2");
    expect(csvCell('@cmd'), "'@cmd");
    expect(csvCell('=HYPERLINK("x")'), '"\'=HYPERLINK(""x"")"');
    for (final c in ['\uFF1D', '\uFF0B', '\uFF0D', '\uFF20']) {
      expect(csvCell('${c}1'), "'${c}1");
    }
    // Excel splits on `;` in many regions.
    expect(csvCell('Phở;=1+1'), "Phở;'=1+1");
    expect(csvCell('Phở; @x;-2'), "Phở;' @x;'-2");
    expect(csvCell('Phở; bún'), 'Phở; bún');
    expect(csvCell('Bánh mì'), 'Bánh mì');
  });

  test('numbers use a dot and drop trailing zeros', () {
    expect(csvNumber(450), '450');
    expect(csvNumber(0.75), '0.75');
    expect(csvNumber(12.5), '12.5');
    expect(csvNumber(1.0), '1');
    expect(csvNumber(0.1 + 0.2), '0.3');
    expect(csvNumber(double.nan), '');
  });

  test('a translated header replaces the keys; a wrong length throws', () {
    final translated = [for (final c in kMealLogCsvColumns) c.toUpperCase()];
    final csv = encodeMealLogCsv(const [], header: translated);
    expect(rows(csv), [translated.join(',')]);
    expect(
      () => encodeMealLogCsv(const [], header: const ['date']),
      throwsArgumentError,
    );
  });

  MealEntry entryOf(MealEstimate meal) => entry('a').copyWith(meal: meal);

  test('a manual meal has empty cells, not zeros, for what was not typed', () {
    final kcalOnly = manualMeal(
      name: 'Chè',
      kcal: const NutrientRange(200, 300),
    );
    expect(
      rows(encodeMealLogCsv([entryOf(kcalOnly)])).last,
      '2026-12-20,2026-12-20T12:00:00.000Z,a,,typed,Chè,1,'
      ',,200,300,,,,,,',
    );
    final withFat = manualMeal(
      name: 'Chè',
      kcal: const NutrientRange(200, 300),
      fat: const NutrientRange(4, 8),
    );
    expect(
      rows(encodeMealLogCsv([entryOf(withFat)])).last,
      endsWith(',typed,Chè,1,,,200,300,,,,,4,8'),
    );
  });

  test('a real zero in a scanned or food-table meal stays a zero', () {
    // Only a scan has a confidence anybody assessed.
    for (final (source, cells) in [
      (MealSource.photo, 'high,scan'),
      (MealSource.foodTable, ',food_table'),
    ]) {
      final water = MealEstimate(
        items: const [
          EstimatedItem(
            name: 'Water',
            grams: NutrientRange(200, 300),
            kcal: NutrientRange.zero,
            protein: NutrientRange.zero,
            carbs: NutrientRange.zero,
            fat: NutrientRange.zero,
          ),
        ],
        confidence: EstimateConfidence.high,
        source: source,
      );
      expect(
        rows(encodeMealLogCsv([entryOf(water)])).last,
        endsWith(',a,$cells,Water,1,200,300,0,0,0,0,0,0,0,0'),
      );
    }
  });

  test('withAmounts: false leaves every figure out', () {
    final csv = encodeMealLogCsv([entry('a')], withAmounts: false);
    expect(rows(csv), [
      'date,eaten_at_utc,meal_id,confidence,estimated_from,item',
      '2026-12-20,2026-12-20T12:00:00.000Z,a,medium,scan,Cơm tấm sườn',
    ]);
    expect(
      () => encodeMealLogCsv(
        const [],
        withAmounts: false,
        header: kMealLogCsvColumns,
      ),
      throwsArgumentError,
    );
  });

  test('the export holds no photo data', () {
    // The whole list on purpose: a new column has to be added here by hand.
    expect(kMealLogCsvColumns, [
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
    ]);
    final text = encodeMealLogCsv([entry('a')]).toLowerCase();
    for (final word in ['photo', 'image', 'base64', 'thumbnail']) {
      expect(text, isNot(contains(word)));
    }
  });
}
