import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/capture/data/photo_prep_worker.dart';
import 'package:snapcal/features/capture/data/picker_cache_sweeper.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';

// Top-level so the isolate closure carries nothing but the path.
PreparedPhoto _prepareFile(String path) {
  final Uint8List bytes;
  try {
    final file = File(path);
    // Before reading: a huge file must not be pulled into memory.
    if (file.lengthSync() > kSourceMaxBytes) {
      throw const PhotoPrepException(PhotoPrepFailure.tooLarge);
    }
    bytes = file.readAsBytesSync();
  } on FileSystemException {
    throw const PhotoPrepException(PhotoPrepFailure.unreadable);
  }
  return preparePhotoSync(bytes);
}

/// Turns the file the picker wrote into a [PreparedPhoto] on a worker isolate.
class PhotoPrepService {
  const PhotoPrepService({
    PickerCacheSweeper sweeper = const PickerCacheSweeper(),
  }) : _sweeper = sweeper;

  final PickerCacheSweeper _sweeper;

  /// Reads [path] inside the isolate (the closure captures only the path, not
  /// the bytes), then deletes that file and sweeps the picker's other cache
  /// leftovers (see [PickerCacheSweeper]) so no copy of the photo stays on disk.
  /// Throws [PhotoPrepException] or [CancelledException]; a worker that dies
  /// surfaces as [PhotoPrepFailure.unreadable].
  Future<PreparedPhoto> prepare(String path, {CancelToken? token}) async {
    try {
      return await runKillable(() => _prepareFile(path), token: token);
    } on WorkerDiedException {
      throw const PhotoPrepException(PhotoPrepFailure.unreadable);
    } finally {
      try {
        await File(path).delete();
      } on Object {
        // Already gone or not ours to delete: nothing to clean up.
      }
      await _sweeper.sweep();
    }
  }
}

final photoPrepServiceProvider = Provider<PhotoPrepService>(
  (ref) => const PhotoPrepService(),
);
