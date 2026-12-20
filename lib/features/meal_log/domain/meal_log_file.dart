import 'dart:convert';

import 'package:snapcal/features/meal_log/domain/meal_entry.dart';

/// Bumped only for a change an older app could not read.
const kMealLogSchemaVersion = 1;

/// What a month file held.
sealed class MealLogDecode {
  const MealLogDecode();
}

class MealLogOk extends MealLogDecode {
  const MealLogOk(this.entries);

  final List<MealEntry> entries;
}

/// Written by a newer app: must be left exactly as it is.
class MealLogNewerVersion extends MealLogDecode {
  const MealLogNewerVersion();
}

/// Not a month file at all (truncated, garbage, wrong shape).
class MealLogCorrupt extends MealLogDecode {
  const MealLogCorrupt();
}

/// Entries that fail to parse, and repeated ids, are dropped one by one; unknown
/// fields are ignored.
MealLogDecode decodeMonth(String raw) {
  final Object? json;
  try {
    json = jsonDecode(raw);
  } on FormatException {
    return const MealLogCorrupt();
  }
  if (json is! Map<String, dynamic>) return const MealLogCorrupt();
  final version = json['v'];
  if (version is! int || version < 1) return const MealLogCorrupt();
  if (version > kMealLogSchemaVersion) return const MealLogNewerVersion();
  final meals = json['meals'];
  if (meals is! List) return const MealLogCorrupt();
  final entries = <MealEntry>[];
  final seen = <String>{};
  for (final item in meals) {
    if (item is! Map<String, dynamic>) continue;
    try {
      final entry = MealEntry.fromJson(item);
      if (seen.add(entry.id)) entries.add(entry);
    } on FormatException {
      continue;
    }
  }
  return MealLogOk(entries);
}

String encodeMonth(List<MealEntry> entries) => jsonEncode({
  'v': kMealLogSchemaVersion,
  'meals': [for (final e in entries) e.toJson()],
});
