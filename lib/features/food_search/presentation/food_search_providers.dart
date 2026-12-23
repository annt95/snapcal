import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/features/food_search/data/food_table_loader.dart';
import 'package:snapcal/features/food_search/domain/food_search.dart';

/// The indexed food tables; freed when nothing shows them any more.
final foodTableProvider = FutureProvider.autoDispose<List<IndexedFood>>(
  (ref) => loadFoodTable(rootBundle),
);
