import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/capture/data/photo_prep_service.dart';
import 'package:snapcal/features/capture/data/picker_cache_sweeper.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('snapcal_prep_'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  File write(String name, List<int> bytes) =>
      File('${dir.path}/$name')..writeAsBytesSync(bytes);

  test('prepares through a real isolate and deletes the source file', () async {
    final file = write(
      'meal.jpg',
      img.encodeJpg(img.Image(width: 2000, height: 1000)),
    );
    final photo = await const PhotoPrepService().prepare(file.path);
    expect(photo.width, 1024);
    expect(photo.jpeg.length, lessThanOrEqualTo(kUploadMaxBytes));
    expect(file.existsSync(), isFalse);
  });

  test('an unreadable file is a typed failure and is still deleted', () async {
    final file = write('junk.jpg', [1, 2, 3]);
    await expectLater(
      const PhotoPrepService().prepare(file.path),
      throwsA(
        isA<PhotoPrepException>().having(
          (e) => e.failure,
          'failure',
          PhotoPrepFailure.unreadable,
        ),
      ),
    );
    expect(file.existsSync(), isFalse);
  });

  test('a missing file is unreadable', () async {
    await expectLater(
      const PhotoPrepService().prepare('${dir.path}/nope.jpg'),
      throwsA(isA<PhotoPrepException>()),
    );
  });

  test('a cancelled token throws CancelledException', () async {
    final file = write(
      'meal.jpg',
      img.encodeJpg(img.Image(width: 64, height: 64)),
    );
    final token = CancelToken()..cancel();
    await expectLater(
      const PhotoPrepService().prepare(file.path, token: token),
      throwsA(isA<CancelledException>()),
    );
  });

  test('sweeps picker leftovers after a prepare, success or failure', () async {
    final service = PhotoPrepService(
      sweeper: PickerCacheSweeper(directory: () async => dir),
    );
    final good = write(
      'meal.jpg',
      img.encodeJpg(img.Image(width: 64, height: 64)),
    );
    final leftover = write('scaled_meal.jpg', [1]);
    await service.prepare(good.path);
    expect(leftover.existsSync(), isFalse);

    final again = write('scaled_other.jpg', [1]);
    final bad = write('junk.jpg', [1, 2, 3]);
    await expectLater(
      service.prepare(bad.path),
      throwsA(isA<PhotoPrepException>()),
    );
    expect(again.existsSync(), isFalse);
  });
}
