import 'dart:async';
import 'dart:io';

import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/domain/meal_log_file.dart';

final _monthPattern = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');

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
    Future<void> Function(File from, String to)? rename,
    List<Duration> renameRetryDelays = defaultRenameRetryDelays,
  }) : _rename = rename ?? ((from, to) async => from.rename(to)),
       _renameRetryDelays = renameRetryDelays;

  /// Waits between the attempts to rename the temp file over the month file.
  static const defaultRenameRetryDelays = [
    Duration(milliseconds: 20),
    Duration(milliseconds: 40),
    Duration(milliseconds: 80),
    Duration(milliseconds: 160),
    Duration(milliseconds: 320),
  ];

  final Directory root;
  final Future<void> Function(File from, String to) _rename;
  final List<Duration> _renameRetryDelays;

  Future<void> _queue = Future<void>.value();

  /// Entries of [yyyyMm] (`2026-12`), oldest first. A missing file is an empty
  /// month. A corrupt file is renamed aside (the user's data is kept for
  /// recovery by hand) and the month starts empty. A file from a newer app
  /// reads as empty and is never touched.
  Future<List<MealEntry>> month(String yyyyMm) =>
      _run(() async => (await _load(yyyyMm)).entries);

  /// Adds the entry, or replaces the one with the same id. It goes into the
  /// month of its [MealEntry.dateKey].
  Future<void> upsert(MealEntry entry) => _run(() async {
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
  Future<void> delete(String id, String yyyyMm) => _run(() async {
    final loaded = await _load(yyyyMm);
    _requireWritable(loaded);
    final entries = [
      for (final e in loaded.entries)
        if (e.id != id) e,
    ];
    if (entries.length == loaded.entries.length) return;
    await _write(yyyyMm, entries);
  });

  Future<T> _run<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    // The queue must keep going after a failed action.
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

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
    final decoded = decodeMonth(await file.readAsString());
    switch (decoded) {
      case MealLogOk(:final entries):
        return _Loaded(_oldestFirst(entries));
      case MealLogNewerVersion():
        return const _Loaded([], readOnly: true);
      case MealLogCorrupt():
        final stamp = DateTime.now().millisecondsSinceEpoch;
        // If this rename fails the error propagates: overwriting the file
        // would destroy what is left of it.
        await _rename(
          file,
          '${root.path}${Platform.pathSeparator}$yyyyMm.corrupt-$stamp.json',
        );
        return const _Loaded([]);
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
    final target = _file(yyyyMm);
    final tmp = File('${target.path}.tmp');
    try {
      await root.create(recursive: true);
      await tmp.writeAsString(encodeMonth(entries), flush: true);
      await _renameWithRetry(tmp, target.path);
    } on Object catch (e) {
      try {
        if (await tmp.exists()) await tmp.delete();
      } on Object {
        // Best effort: the next write overwrites the temp file anyway.
      }
      if (e is MealLogWriteException) rethrow;
      throw MealLogWriteException('could not write $yyyyMm: $e');
    }
  }

  /// On Windows, Defender or the indexer can hold the file we just wrote for a
  /// moment and the rename fails with "access denied"; a short wait clears it.
  Future<void> _renameWithRetry(File from, String to) async {
    for (var attempt = 0; ; attempt++) {
      try {
        await _rename(from, to);
        return;
      } on FileSystemException {
        if (attempt >= _renameRetryDelays.length) rethrow;
        await Future<void>.delayed(_renameRetryDelays[attempt]);
      }
    }
  }

  static List<MealEntry> _oldestFirst(List<MealEntry> entries) =>
      [...entries]..sort((a, b) => a.eatenAt.compareTo(b.eatenAt));
}

class _Loaded {
  const _Loaded(this.entries, {this.readOnly = false});

  final List<MealEntry> entries;
  final bool readOnly;
}
