import 'dart:convert';

import 'package:snapcal/features/estimate/domain/estimate_name.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';

/// Bumped only for a change an older app could not read.
const kFavouritesSchemaVersion = 1;

/// Keeps the file small and the list short enough to scan by eye.
const kMaxFavourites = 50;

/// The list already holds [kMaxFavourites].
class FavouritesFullException implements Exception {
  const FavouritesFullException();
}

/// The file was written by a newer app, so this one cannot read the list.
class FavouritesNewerVersionException implements Exception {
  const FavouritesNewerVersionException();
}

/// A meal kept for quick add. It has no date: adding it makes a new log entry.
class Favourite {
  const Favourite({required this.id, required this.name, required this.meal});

  /// Throws [FormatException] on anything off-type or out of bounds.
  factory Favourite.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) throw const FormatException('bad id');
    final name = json['name'];
    if (name is! String) throw const FormatException('name must be a string');
    final clean = cleanItemName(name);
    if (clean.isEmpty) throw const FormatException('name is empty');
    final meal = json['meal'];
    if (meal is! Map<String, dynamic>) {
      throw const FormatException('meal must be an object');
    }
    return Favourite(id: id, name: clean, meal: MealEstimate.fromJson(meal));
  }

  final String id;
  final String name;
  final MealEstimate meal;

  /// The name a new favourite starts with: its dishes.
  static String defaultName(MealEstimate meal) =>
      cleanItemName(meal.items.map((i) => i.name).join(', '));

  /// Whether this is a favourite of exactly [other], whatever it was named.
  bool holds(MealEstimate other) =>
      jsonEncode(meal.toJson()) == jsonEncode(other.toJson());

  Favourite renamed(String name) => Favourite(id: id, name: name, meal: meal);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'meal': meal.toJson(),
  };
}

/// What the favourites file held.
sealed class FavouritesDecode {
  const FavouritesDecode();
}

class FavouritesOk extends FavouritesDecode {
  const FavouritesOk(this.favourites);

  final List<Favourite> favourites;
}

/// Written by a newer app: must be left exactly as it is.
class FavouritesNewerVersion extends FavouritesDecode {
  const FavouritesNewerVersion();
}

class FavouritesCorrupt extends FavouritesDecode {
  const FavouritesCorrupt();
}

/// Favourites that fail to parse, and repeated ids, are dropped one by one.
FavouritesDecode decodeFavourites(String raw) {
  final Object? json;
  try {
    json = jsonDecode(raw);
  } on FormatException {
    return const FavouritesCorrupt();
  }
  if (json is! Map<String, dynamic>) return const FavouritesCorrupt();
  final version = json['v'];
  if (version is! int || version < 1) return const FavouritesCorrupt();
  if (version > kFavouritesSchemaVersion) return const FavouritesNewerVersion();
  final list = json['favourites'];
  if (list is! List) return const FavouritesCorrupt();
  final favourites = <Favourite>[];
  final seen = <String>{};
  for (final item in list) {
    if (item is! Map<String, dynamic>) continue;
    try {
      final favourite = Favourite.fromJson(item);
      if (seen.add(favourite.id)) favourites.add(favourite);
    } on FormatException {
      continue;
    }
  }
  return FavouritesOk(favourites);
}

String encodeFavourites(List<Favourite> favourites) => jsonEncode({
  'v': kFavouritesSchemaVersion,
  'favourites': [for (final f in favourites) f.toJson()],
});
