import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:snapcal/features/capture/data/photo_prep_worker.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';

/// A smooth gradient: compresses well, so size limits are not the issue.
img.Image _gradient(int w, int h) {
  final image = img.Image(width: w, height: h);
  for (final p in image) {
    p
      ..r = p.x * 255 ~/ w
      ..g = p.y * 255 ~/ h
      ..b = 128;
  }
  return image;
}

/// Pseudo-random noise: the worst case for JPEG size.
img.Image _noise(int w, int h) {
  final rnd = math.Random(7);
  final image = img.Image(width: w, height: h);
  for (final p in image) {
    p
      ..r = rnd.nextInt(256)
      ..g = rnd.nextInt(256)
      ..b = rnd.nextInt(256);
  }
  return image;
}

Uint8List _jpg(img.Image image, {int quality = 95}) =>
    img.encodeJpg(image, quality: quality);

bool _hasMarker(Uint8List jpeg, List<int> signature) {
  // JPEG segments start with 0xFF, marker; scan for the APPn marker followed
  // (after the 2-byte length) by the identifier.
  for (var i = 0; i + 4 + signature.length < jpeg.length; i++) {
    if (jpeg[i] != 0xFF) continue;
    final marker = jpeg[i + 1];
    if (marker != 0xE1 && marker != 0xE2) continue;
    var match = true;
    for (var j = 0; j < signature.length; j++) {
      if (jpeg[i + 4 + j] != signature[j]) {
        match = false;
        break;
      }
    }
    if (match) return true;
  }
  return false;
}

final _exifId = 'Exif\u0000\u0000'.codeUnits;
final _iccId = 'ICC_PROFILE\u0000'.codeUnits;

void main() {
  test('a 4000x3000 photo ends with a 1024 px long edge, aspect kept', () {
    final out = preparePhotoSync(_jpg(_gradient(4000, 3000)));
    expect(out.width, 1024);
    expect((out.height - 768).abs(), lessThanOrEqualTo(1));
    final decoded = img.decodeJpg(out.jpeg)!;
    expect(decoded.width, out.width);
    expect(decoded.height, out.height);
  });

  test('a portrait photo is limited on its height', () {
    final out = preparePhotoSync(_jpg(_gradient(1500, 3000)));
    expect(out.height, 1024);
    expect((out.width - 512).abs(), lessThanOrEqualTo(1));
  });

  test('a small photo is not upscaled', () {
    final out = preparePhotoSync(_jpg(_gradient(800, 600)));
    expect((out.width, out.height), (800, 600));
  });

  test('EXIF orientation 6 is baked in and the tag is gone', () {
    final source = _gradient(400, 200);
    source.exif.imageIfd.orientation = 6;
    final out = preparePhotoSync(_jpg(source));
    expect((out.width, out.height), (200, 400));
    final decoded = img.decodeJpg(out.jpeg)!;
    expect(decoded.exif.imageIfd.orientation, isNull);
    expect(_hasMarker(out.jpeg, _exifId), isFalse);
  });

  test('GPS EXIF and ICC profile do not survive', () {
    final source = _gradient(640, 480);
    source.exif.gpsIfd.gpsLatitude = 10.762622;
    source.exif.gpsIfd.gpsLongitude = 106.660172;
    source.exif.imageIfd.make = 'TestCam';
    source.iccProfile = img.IccProfile(
      'test',
      img.IccProfileCompression.none,
      Uint8List.fromList(List.filled(64, 1)),
    );
    final input = _jpg(source);
    // Sanity: the input really carries both, or the assertions below prove
    // nothing.
    expect(_hasMarker(input, _exifId), isTrue);
    expect(_hasMarker(input, _iccId), isTrue);

    final out = preparePhotoSync(input);
    expect(_hasMarker(out.jpeg, _exifId), isFalse);
    expect(_hasMarker(out.jpeg, _iccId), isFalse);
    final decoded = img.decodeJpg(out.jpeg)!;
    expect(decoded.exif.isEmpty, isTrue);
  });

  test('a noisy photo falls back to a lower quality and fits 1 MiB', () {
    final noisy = _noise(1024, 1024);
    // At the first rung (80) this input is over the limit, so the ladder is
    // really exercised.
    expect(
      img.encodeJpg(noisy, quality: kJpegQualities.first).length,
      greaterThan(kUploadMaxBytes),
    );
    final out = preparePhotoSync(_jpg(noisy, quality: 100));
    expect(out.jpeg.length, lessThanOrEqualTo(kUploadMaxBytes));
    expect(math.max(out.width, out.height), lessThanOrEqualTo(kUploadMaxEdge));
  });

  test('bytes that are not an image are unreadable', () {
    expect(
      () => preparePhotoSync(Uint8List.fromList([1, 2, 3, 4, 5])),
      throwsA(
        isA<PhotoPrepException>().having(
          (e) => e.failure,
          'failure',
          PhotoPrepFailure.unreadable,
        ),
      ),
    );
  });
}
