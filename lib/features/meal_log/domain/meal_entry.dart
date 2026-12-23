import 'dart:math';

import 'package:snapcal/features/estimate/domain/meal_estimate.dart';

final _dateKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// A fresh entry id: time plus 32 random bits, URL-safe (it is a route
/// parameter and part of no file name).
String newMealId(DateTime now, [Random? random]) {
  final r = random ?? Random.secure();
  final time = now.toUtc().microsecondsSinceEpoch.toRadixString(36);
  final salt = r.nextInt(1 << 32).toRadixString(36);
  return '$time-$salt';
}

/// `yyyy-MM` of a `yyyy-MM-dd` date key: the month file the entry lives in.
String monthOfDateKey(String dateKey) => dateKey.substring(0, 7);

/// One saved meal. [dateKey] is the device-local calendar day at save time
/// (`localDateKey`), fixed from then on: travelling across time zones never
/// moves an entry to another day. The photo is not stored.
class MealEntry {
  const MealEntry({
    required this.id,
    required this.eatenAt,
    required this.dateKey,
    required this.meal,
    required this.updatedAt,
  });

  /// Throws [FormatException] on anything off-type or out of bounds, so one
  /// damaged entry can be dropped without losing the rest of its month.
  factory MealEntry.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String || !_idPattern.hasMatch(id)) {
      throw const FormatException('bad id');
    }
    final dateKey = json['dateKey'];
    if (dateKey is! String || !isRealDateKey(dateKey)) {
      throw const FormatException('bad dateKey');
    }
    final meal = json['meal'];
    if (meal is! Map<String, dynamic>) {
      throw const FormatException('meal must be an object');
    }
    return MealEntry(
      id: id,
      eatenAt: _utc(json['eatenAt']),
      dateKey: dateKey,
      meal: MealEstimate.fromJson(meal),
      updatedAt: _utc(json['updatedAt']),
    );
  }

  final String id;

  /// UTC.
  final DateTime eatenAt;
  final String dateKey;
  final MealEstimate meal;

  /// UTC.
  final DateTime updatedAt;

  MealEntry copyWith({MealEstimate? meal, DateTime? updatedAt}) => MealEntry(
    id: id,
    eatenAt: eatenAt,
    dateKey: dateKey,
    meal: meal ?? this.meal,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'eatenAt': eatenAt.toUtc().toIso8601String(),
    'dateKey': dateKey,
    'meal': meal.toJson(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };
}

DateTime _utc(Object? raw) {
  final parsed = raw is String ? DateTime.tryParse(raw) : null;
  if (parsed == null) throw const FormatException('bad timestamp');
  return parsed.toUtc();
}

/// True for a `yyyy-MM-dd` key that is a real calendar date.
bool isRealDateKey(String key) {
  if (!_dateKeyPattern.hasMatch(key)) return false;
  final y = int.parse(key.substring(0, 4));
  final m = int.parse(key.substring(5, 7));
  final d = int.parse(key.substring(8, 10));
  final date = DateTime.utc(y, m, d);
  // DateTime rolls 02-30 over to 03-02; a real date round-trips.
  return date.year == y && date.month == m && date.day == d;
}
