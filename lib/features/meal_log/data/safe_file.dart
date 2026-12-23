import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The file pattern shared by the stores in `meal_log/`.

/// Runs file actions one after the other, so reads see finished writes and two
/// writes never interleave.
class SerialQueue {
  Future<void> _queue = Future<void>.value();

  Future<T> run<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    // The queue must keep going after a failed action.
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}

/// The file as text, or null when it is not valid UTF-8: the stores treat that
/// as corrupt, not as an error to retry (`readAsString` would throw for ever).
Future<String?> readUtf8OrNull(File file) async {
  final bytes = await file.readAsBytes();
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return null;
  }
}

typedef RenameFile = Future<void> Function(File from, String to);

Future<void> renameFile(File from, String to) async => from.rename(to);

/// Waits between the attempts to rename the temp file over the target.
const kRenameRetryDelays = [
  Duration(milliseconds: 20),
  Duration(milliseconds: 40),
  Duration(milliseconds: 80),
  Duration(milliseconds: 160),
  Duration(milliseconds: 320),
];

/// Writes [contents] to `<target>.tmp` and renames it over [target]: a crash or
/// a full disk leaves the old file whole. Throws what the file system threw.
Future<void> writeFileAtomically(
  File target,
  String contents, {
  required RenameFile rename,
  required List<Duration> retryDelays,
}) async {
  final tmp = File('${target.path}.tmp');
  try {
    await target.parent.create(recursive: true);
    await tmp.writeAsString(contents, flush: true);
    await _renameWithRetry(tmp, target.path, rename, retryDelays);
  } on Object {
    try {
      if (await tmp.exists()) await tmp.delete();
    } on Object {
      // Best effort: the next write overwrites the temp file anyway.
    }
    rethrow;
  }
}

/// On Windows, Defender or the indexer can hold the file we just wrote for a
/// moment and the rename fails with "access denied"; a short wait clears it.
Future<void> _renameWithRetry(
  File from,
  String to,
  RenameFile rename,
  List<Duration> retryDelays,
) async {
  for (var attempt = 0; ; attempt++) {
    try {
      await rename(from, to);
      return;
    } on FileSystemException {
      if (attempt >= retryDelays.length) rethrow;
      await Future<void>.delayed(retryDelays[attempt]);
    }
  }
}
