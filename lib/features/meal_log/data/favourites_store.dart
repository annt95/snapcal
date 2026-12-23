import 'dart:io';

import 'package:snapcal/features/estimate/domain/estimate_name.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
import 'package:snapcal/features/meal_log/data/safe_file.dart';
import 'package:snapcal/features/meal_log/domain/favourite.dart';

/// `favourites.json` under [root], with the same file pattern as
/// [MealLogStore]. Writes throw [MealLogWriteException].
class FavouritesStore {
  FavouritesStore(
    this.root, {
    RenameFile? rename,
    List<Duration> renameRetryDelays = kRenameRetryDelays,
  }) : _rename = rename ?? renameFile,
       _renameRetryDelays = renameRetryDelays;

  final Directory root;
  final RenameFile _rename;
  final List<Duration> _renameRetryDelays;
  final _queue = SerialQueue();

  File get _file =>
      File('${root.path}${Platform.pathSeparator}favourites.json');

  /// Oldest first. Missing and corrupt (moved aside) files read as empty. A
  /// newer-version file throws [FavouritesNewerVersionException], so it is not
  /// shown as "no favourites"; it is never touched.
  Future<List<Favourite>> list() => _queue.run(() async {
    final loaded = await _load();
    if (loaded.readOnly) throw const FavouritesNewerVersionException();
    return loaded.favourites;
  });

  /// Throws [FavouritesFullException] at [kMaxFavourites].
  Future<void> add(Favourite favourite) => _change((favourites) {
    if (favourites.length >= kMaxFavourites) {
      throw const FavouritesFullException();
    }
    return [...favourites, favourite];
  });

  /// Does nothing when [name] has nothing usable or [id] is gone.
  Future<void> rename(String id, String name) => _change((favourites) {
    final clean = cleanItemName(name);
    if (clean.isEmpty || !favourites.any((f) => f.id == id)) return null;
    return [for (final f in favourites) f.id == id ? f.renamed(clean) : f];
  });

  Future<void> remove(String id) => _change((favourites) {
    if (!favourites.any((f) => f.id == id)) return null;
    return [
      for (final f in favourites)
        if (f.id != id) f,
    ];
  });

  /// Read, change, write as one queued step. A null change writes nothing.
  Future<void> _change(
    List<Favourite>? Function(List<Favourite> current) change,
  ) => _queue.run(() async {
    final loaded = await _load();
    if (loaded.readOnly) {
      throw const MealLogWriteException(
        'favourites were written by a newer version of the app',
      );
    }
    final next = change(loaded.favourites);
    if (next == null) return;
    try {
      await writeFileAtomically(
        _file,
        encodeFavourites(next),
        rename: _rename,
        retryDelays: _renameRetryDelays,
      );
    } on Object catch (e) {
      throw MealLogWriteException('could not write favourites: $e');
    }
  });

  Future<({List<Favourite> favourites, bool readOnly})> _load() async {
    final file = _file;
    if (!await file.exists()) {
      return (favourites: <Favourite>[], readOnly: false);
    }
    final raw = await readUtf8OrNull(file);
    final decoded = raw == null
        ? const FavouritesCorrupt()
        : decodeFavourites(raw);
    switch (decoded) {
      case FavouritesOk(:final favourites):
        return (favourites: favourites, readOnly: false);
      case FavouritesNewerVersion():
        return (favourites: <Favourite>[], readOnly: true);
      case FavouritesCorrupt():
        final stamp = DateTime.now().millisecondsSinceEpoch;
        // If this rename fails the error propagates: overwriting the file
        // would destroy what is left of it.
        await _rename(
          file,
          '${root.path}${Platform.pathSeparator}favourites.corrupt-$stamp.json',
        );
        return (favourites: <Favourite>[], readOnly: false);
    }
  }
}
