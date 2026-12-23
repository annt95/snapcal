import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_search.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';

/// Reads every bundled food table and indexes it for search. Decoding, parsing
/// and folding thousands of rows is too slow for the UI thread.
Future<List<IndexedFood>> loadFoodTable(AssetBundle bundle) async {
  final files = [
    for (final source in kFoodSources)
      (await bundle.load('assets/foods/${source.file}')).buffer.asUint8List(),
  ];
  // The closure may hold plain data only, never the bundle.
  return runKillable(() => _index(files));
}

List<IndexedFood> _index(List<Uint8List> files) => [
  for (final bytes in files)
    for (final row in parseFoodTable(utf8.decode(bytes)).rows) IndexedFood(row),
];
