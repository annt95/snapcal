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

  test('a photo exactly at the limit is not resized', () {
    final out = preparePhotoSync(_jpg(_gradient(1024, 768)));
    expect((out.width, out.height), (1024, 768));
  });

  test('a 1x1 photo survives', () {
    final out = preparePhotoSync(_jpg(_gradient(1, 1)));
    expect((out.width, out.height), (1, 1));
  });

  test('an extreme panorama keeps at least one pixel on the short edge', () {
    final out = preparePhotoSync(_jpg(_gradient(6000, 2)));
    expect(out.width, 1024);
    expect(out.height, greaterThanOrEqualTo(1));
    expect(img.decodeJpg(out.jpeg), isNotNull);
  });

  test('EXIF orientation 8 and 3 are baked', () {
    for (final (orientation, w, h) in [(8, 200, 400), (3, 400, 200)]) {
      final source = _gradient(400, 200);
      source.exif.imageIfd.orientation = orientation;
      final out = preparePhotoSync(_jpg(source));
      expect(
        (out.width, out.height),
        (w, h),
        reason: 'orientation $orientation',
      );
    }
  });

  test('a large oriented photo is rotated and then limited', () {
    final source = _gradient(3000, 1500);
    source.exif.imageIfd.orientation = 6;
    final out = preparePhotoSync(_jpg(source));
    expect(out.height, 1024);
    expect((out.width - 512).abs(), lessThanOrEqualTo(1));
  });

  test('a PNG with alpha is accepted and encoded as JPEG', () {
    final source = img.Image(width: 300, height: 200, numChannels: 4);
    img.fill(source, color: img.ColorRgba8(10, 200, 30, 0));
    final out = preparePhotoSync(img.encodePng(source));
    expect(out.jpeg[0], 0xFF);
    expect(out.jpeg[1], 0xD8);
    expect((out.width, out.height), (300, 200));
  });

  test('an empty input is unreadable', () {
    expect(
      () => preparePhotoSync(Uint8List(0)),
      throwsA(isA<PhotoPrepException>()),
    );
  });

  test('a truncated JPEG is a PhotoPrepException or still decodes', () {
    final full = _jpg(_noise(256, 256));
    final cut = Uint8List.sublistView(full, 0, full.length ~/ 2);
    try {
      final out = preparePhotoSync(cut);
      expect(out.jpeg.length, lessThanOrEqualTo(kUploadMaxBytes));
    } on PhotoPrepException {
      // acceptable: typed failure
    }
  });

  test('a tall extreme strip also keeps one pixel', () {
    final out = preparePhotoSync(_jpg(_gradient(2, 6000)));
    expect(out.height, 1024);
    expect(out.width, greaterThanOrEqualTo(1));
  });

  test('a PNG header claiming a huge canvas is rejected before decoding', () {
    // 30000x30000 trips package:image's own cap; 10000x10000 (100 MP) only ours.
    for (final side in [30000, 10000]) {
      expect(
        () => preparePhotoSync(_pngHeaderOnly(side, side)),
        throwsA(
          isA<PhotoPrepException>().having(
            (e) => e.failure,
            'failure',
            PhotoPrepFailure.tooLarge,
          ),
        ),
        reason: '${side}x$side',
      );
    }
  });

  test('input over the byte cap is rejected', () {
    expect(
      () => preparePhotoSync(Uint8List(kSourceMaxBytes + 1)),
      throwsA(
        isA<PhotoPrepException>().having(
          (e) => e.failure,
          'failure',
          PhotoPrepFailure.tooLarge,
        ),
      ),
    );
  });
}

/// A PNG signature plus a valid IHDR chunk that claims [w]x[h], then IEND.
/// No pixel data: a decoder that trusted the header would try to allocate it.
Uint8List _pngHeaderOnly(int w, int h) {
  final ihdr = ByteData(13)
    ..setUint32(0, w)
    ..setUint32(4, h)
    ..setUint8(8, 8)
    ..setUint8(9, 2);
  final b = BytesBuilder()
    ..add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  _pngChunk(b, 'IHDR', ihdr.buffer.asUint8List());
  _pngChunk(b, 'IEND', Uint8List(0));
  return b.toBytes();
}

void _pngChunk(BytesBuilder b, String type, Uint8List data) {
  final body = Uint8List.fromList([...type.codeUnits, ...data]);
  b.add((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List());
  b.add(body);
  b.add((ByteData(4)..setUint32(0, _crc32(body))).buffer.asUint8List());
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
