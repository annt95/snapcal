import 'dart:typed_data';

/// Longest edge, in pixels, of the photo that leaves the phone.
const int kUploadMaxEdge = 1024;

/// Upper bound for the prepared JPEG (1 MiB).
const int kUploadMaxBytes = 1024 * 1024;

/// JPEG qualities tried in order until the result fits [kUploadMaxBytes].
const List<int> kJpegQualities = [80, 70, 60, 50];

/// A meal photo ready to be shown and, later, estimated: baked orientation,
/// no EXIF / GPS / ICC, long edge at most [kUploadMaxEdge], at most
/// [kUploadMaxBytes].
class PreparedPhoto {
  const PreparedPhoto({
    required this.jpeg,
    required this.width,
    required this.height,
  });

  final Uint8List jpeg;
  final int width;
  final int height;
}

enum PhotoPrepFailure {
  /// The bytes are not an image we can decode.
  unreadable,

  /// Even the lowest quality in [kJpegQualities] stays above [kUploadMaxBytes].
  tooLarge,
}

class PhotoPrepException implements Exception {
  const PhotoPrepException(this.failure);

  final PhotoPrepFailure failure;

  @override
  String toString() => 'PhotoPrepException($failure)';
}
