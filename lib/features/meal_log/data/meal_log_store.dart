import 'dart:async';
import 'dart:io';

import 'package:snapcal/features/meal_log/data/safe_file.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/domain/meal_log_file.dart';

final _monthPattern = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');
final _monthFilePattern = RegExp(r'^(\d{4}-(?:0[1-9]|1[0-2]))\.json$');
final _corruptFilePattern = RegExp(r'^\d{4}-\d{2}\.corrupt-');

/// A write that could not be made (month written by a newer app, or the disk
/// refused). The log on disk is unchanged.
class MealLogWriteException implements Exception {
  const MealLogWriteException(this.message);

  final String message;

  @override
  String toString() => 'MealLogWriteException: $message';
}

/// One JSON file per month under [root] (`2026-12.json`).
///
/// Every call goes through one queue, so reads see finished writes and two
/// writes never interleave. A write goes to `<month>.json.tmp` and is renamed
/// over the month file: a crash or a full disk leaves the old file whole.
class MealLogStore {
  MealLogStore(
    this.root, {
    RenameFile? rename,
    List<Duration> renameRetryDelays = defaultRenameRetryDelays,
  }) : _rename = rename ?? renameFile,
       _renameRetryDelays = renameRetryDelays;

  static const defaultRenameRetryDelays = kRenameRetryDelays;

  final Directory root;
  final RenameFile _rename;
  final List<Duration> _renameRetryDelays;

  final _queue = SerialQueue();

  /// Entries of [yyyyMm] (`2026-12`), oldest first. A missing file is an empty
  /// month. A corrupt file is renamed aside (the user's data is kept for
  /// recovery by hand) and the month starts empty. A file from a newer app
  /// reads as empty and is never touched.
  Future<List<MealEntry>> month(String yyyyMm) =>
      _queue.run(() async => (await _load(yyyyMm)).entries);

  /// Every entry that can be read, oldest month first. `complete` is false when
  /// some of the log is missing from it: a month or entry that is damaged (now,
  /// or set aside earlier) or was written by a newer app.
  Future<({List<MealEntry> entries, bool complete})> all() {
    return _queue.run(() async {
      final months = <String>[];
      var complete = true;
      if (await root.exists()) {
        await for (final file in root.list()) {
          final name = file.uri.pathSegments.last;
          if (_corruptFilePattern.hasMatch(name)) complete = false;
          final month = _monthFilePattern.firstMatch(name)?.group(1);
          if (file is File && month != null) months.add(month);
        }
      }
      months.sort();
      final entries = <MealEntry>[];
      for (final month in months) {
        try {
          final loaded = await _load(month);
          entries.addAll(loaded.entries);
          if (!loaded.complete) complete = false;
        } on FileSystemException {
          // One unreadable month must not cost the user the others.
          complete = false;
        }
      }
      return (entries: entries, complete: complete);
    });
  }

  /// Adds the entry, or replaces the one with the same id. It goes into the
  /// month of its [MealEntry.dateKey].
  Future<void> upsert(MealEntry entry) => _queue.run(() async {
    final month = monthOfDateKey(entry.dateKey);
    final loaded = await _load(month);
    _requireWritable(loaded);
    final entries = [
      for (final e in loaded.entries)
        if (e.id != entry.id) e,
      entry,
    ];
    await _write(month, entries);
  });

  /// Removes the entry with [id] from [yyyyMm]; nothing happens if it is not
  /// there.
  Future<void> delete(String id, String yyyyMm) => _queue.run(() async {
    final loaded = await _load(yyyyMm);
    _requireWritable(loaded);
    final entries = [
      for (final e in loaded.entries)
        if (e.id != id) e,
    ];
    if (entries.length == loaded.entries.length) return;
    await _write(yyyyMm, entries);
  });

  File _file(String yyyyMm) {
    // The month ends up in a file name: nothing but a real month may.
    if (!_monthPattern.hasMatch(yyyyMm)) {
      throw ArgumentError.value(yyyyMm, 'yyyyMm', 'not a yyyy-MM month');
    }
    return File('${root.path}${Platform.pathSeparator}$yyyyMm.json');
  }

  Future<_Loaded> _load(String yyyyMm) async {
    final file = _file(yyyyMm);
    if (!await file.exists()) return const _Loaded([]);
    final raw = await readUtf8OrNull(file);
    final decoded = raw == null ? const MealLogCorrupt() : decodeMonth(raw);
    switch (decoded) {
      case MealLogOk(:final entries, :final complete):
        return _Loaded(_oldestFirst(entries), complete: complete);
      case MealLogNewerVersion():
        return const _Loaded([], readOnly: true, complete: false);
      case MealLogCorrupt():
        final stamp = DateTime.now().millisecondsSinceEpoch;
        // If this rename fails the error propagates: overwriting the file
        // would destroy what is left of it.
        await _rename(
          file,
          '${root.path}${Platform.pathSeparator}$yyyyMm.corrupt-$stamp.json',
        );
        return const _Loaded([], complete: false);
    }
  }

  void _requireWritable(_Loaded loaded) {
    if (loaded.readOnly) {
      throw const MealLogWriteException(
        'this month was written by a newer version of the app',
      );
    }
  }

  Future<void> _write(String yyyyMm, List<MealEntry> entries) async {
    try {
      await writeFileAtomically(
        _file(yyyyMm),
        encodeMonth(entries),
        rename: _rename,
        retryDelays: _renameRetryDelays,
      );
    } on Object catch (e) {
      throw MealLogWriteException('could not write $yyyyMm: $e');
    }
  }

  static List<MealEntry> _oldestFirst(List<MealEntry> entries) =>
      [...entries]..sort((a, b) => a.eatenAt.compareTo(b.eatenAt));
}

class _Loaded {
  const _Loaded(this.entries, {this.readOnly = false, this.complete = true});

  final List<MealEntry> entries;
  final bool readOnly;

  /// False when [entries] is not everything the month file held.
  final bool complete;
}
