import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:snapcal/features/capture/domain/prepared_photo.dart';

/// Decodes [input], bakes its orientation, shrinks it to [kUploadMaxEdge],
/// drops every piece of metadata and encodes a JPEG of at most
/// [kUploadMaxBytes].
///
/// Pure and synchronous: it runs inside the isolate started by
/// `PhotoPrepService`, never on the UI thread. Throws [PhotoPrepException].
PreparedPhoto preparePhotoSync(Uint8List input) {
  try {
    return _prepare(input);
  } on PhotoPrepException {
    rethrow;
  } on Object {
    // package:image throws its own exception types (and RangeError / StateError
    // on malformed data); the UI only knows PhotoPrepException.
    throw const PhotoPrepException(PhotoPrepFailure.unreadable);
  }
}

PreparedPhoto _prepare(Uint8List input) {
  if (input.length > kSourceMaxBytes) {
    throw const PhotoPrepException(PhotoPrepFailure.tooLarge);
  }
  // Read the size from the header first: a tiny file can claim a huge canvas
  // and a full decode would exhaust memory (decompression bomb).
  final decoder = img.findDecoderForData(input);
  final img.DecodeInfo? info;
  try {
    info = decoder?.startDecode(input);
  } on img.ImageException catch (e) {
    // package:image has its own pixel cap (2^28) and throws from the header
    // scan; that is "too big", not "corrupt".
    if (e.message.contains('exceed the maximum')) {
      throw const PhotoPrepException(PhotoPrepFailure.tooLarge);
    }
    rethrow;
  }
  if (info == null) {
    throw const PhotoPrepException(PhotoPrepFailure.unreadable);
  }
  if (info.width * info.height > kSourceMaxPixels) {
    throw const PhotoPrepException(PhotoPrepFailure.tooLarge);
  }

  final decoded = img.decodeImage(input);
  if (decoded == null) {
    throw const PhotoPrepException(PhotoPrepFailure.unreadable);
  }

  var image = img.bakeOrientation(decoded);

  final longEdge = math.max(image.width, image.height);
  if (longEdge > kUploadMaxEdge) {
    final landscape = image.width >= image.height;
    final shortEdge = math.min(image.width, image.height);
    // Both edges explicit: letting copyResize derive the short one rounds a
    // 6000x2 panorama to 0 px, which cannot be encoded.
    final scaledShort = math.max(
      1,
      (shortEdge * kUploadMaxEdge / longEdge).round(),
    );
    image = img.copyResize(
      image,
      width: landscape ? kUploadMaxEdge : scaledShort,
      height: landscape ? scaledShort : kUploadMaxEdge,
      interpolation: img.Interpolation.average,
    );
  }

  // package:image writes EXIF (GPS included) back out on encode unless it is
  // emptied; ICC and text chunks are dropped too so nothing identifying leaves.
  image.exif = img.ExifData();
  image.iccProfile = null;
  image.textData = null;

  for (final quality in kJpegQualities) {
    final jpeg = img.encodeJpg(image, quality: quality);
    if (jpeg.length <= kUploadMaxBytes) {
      return PreparedPhoto(
        jpeg: jpeg,
        width: image.width,
        height: image.height,
      );
    }
  }
  throw const PhotoPrepException(PhotoPrepFailure.tooLarge);
}
