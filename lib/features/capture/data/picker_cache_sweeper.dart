import 'dart:io';

import 'package:path_provider/path_provider.dart';

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);
final _cameraTemp = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\d*'
  r'\.(jpg|jpeg|png|webp|heic|heif)$',
  caseSensitive: false,
);

/// Deletes the copies image_picker_android leaves in the app cache directory.
///
/// For a gallery pick with a max size the plugin copies the original into
/// `<cache>/<uuid>/<name>` and keeps it after scaling; scaled copies are
/// `<cache>/scaled_<name>`; camera temp files are `<cache>/<uuid><digits>.jpg`.
/// Only those three shapes are touched, so the engine's own cache entries and
/// anything else stay put.
class PickerCacheSweeper {
  const PickerCacheSweeper({this.directory});

  /// Overrides the cache directory (tests). Defaults to the platform's
  /// temporary directory, which is Android's `cacheDir`.
  final Future<Directory> Function()? directory;

  /// Never throws: a leftover is a privacy nicety, not worth failing a scan.
  Future<void> sweep() async {
    try {
      final dir = await (directory ?? getTemporaryDirectory)();
      if (!await dir.exists()) return;
      await for (final entity in dir.list(followLinks: false)) {
        final name = entity.uri.pathSegments.lastWhere(
          (s) => s.isNotEmpty,
          orElse: () => '',
        );
        try {
          if (entity is Directory && _uuid.hasMatch(name)) {
            await entity.delete(recursive: true);
          } else if (entity is File &&
              (name.startsWith('scaled_') || _cameraTemp.hasMatch(name))) {
            await entity.delete();
          }
        } on Object {
          // Gone already or in use: leave it.
        }
      }
    } on Object {
      // Ignored on purpose, see above.
    }
  }
}
