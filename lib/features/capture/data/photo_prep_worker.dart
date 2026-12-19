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
  final decoded = img.decodeImage(input);
  if (decoded == null) {
    throw const PhotoPrepException(PhotoPrepFailure.unreadable);
  }

  var image = img.bakeOrientation(decoded);

  final longEdge = math.max(image.width, image.height);
  if (longEdge > kUploadMaxEdge) {
    final landscape = image.width >= image.height;
    image = img.copyResize(
      image,
      width: landscape ? kUploadMaxEdge : null,
      height: landscape ? null : kUploadMaxEdge,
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
