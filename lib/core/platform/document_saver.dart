import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/platform/platform_channel.dart';

enum SaveDocumentResult {
  saved,

  /// The user closed the system screen without choosing a place.
  cancelled,
  failed,
}

/// Saves a text file (UTF-8) where the user chooses, through the system
/// "save as" screen (`DocumentSaver.kt`). No permission is needed, and no copy
/// of the file is left in the app's own storage.
class DocumentSaver {
  const DocumentSaver();

  /// [name] is only a suggestion: the user can change it on that screen.
  Future<SaveDocumentResult> save({
    required String name,
    required String mimeType,
    required String text,
  }) async {
    try {
      final saved = await platformChannel.invokeMethod<bool>('saveDocument', {
        'name': name,
        'mimeType': mimeType,
        'bytes': utf8.encode(text),
      });
      return saved ?? false
          ? SaveDocumentResult.saved
          : SaveDocumentResult.cancelled;
    } on PlatformException {
      return SaveDocumentResult.failed;
    } on MissingPluginException {
      return SaveDocumentResult.failed;
    }
  }
}

final documentSaverProvider = Provider<DocumentSaver>(
  (ref) => const DocumentSaver(),
);
