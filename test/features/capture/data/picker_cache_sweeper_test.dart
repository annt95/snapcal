import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/capture/data/picker_cache_sweeper.dart';

void main() {
  late Directory dir;
  const uuid = '123e4567-e89b-12d3-a456-426614174000';

  setUp(() => dir = Directory.systemTemp.createTempSync('snapcal_sweep_'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  File file(String name) => File('${dir.path}/$name')..writeAsStringSync('x');

  test('deletes picker leftovers and nothing else', () async {
    Directory('${dir.path}/$uuid').createSync();
    File('${dir.path}/$uuid/meal.jpg').writeAsStringSync('x');
    final scaled = file('scaled_meal.jpg');
    final camera = file('$uuid${DateTime.now().millisecondsSinceEpoch}.jpg');
    final cameraBare = file('$uuid.jpg');

    final engine = Directory('${dir.path}/flutter_engine')..createSync();
    final notes = file('foo.txt');
    final jpgOther = file('holiday.jpg');
    final other = Directory('${dir.path}/not-a-uuid')..createSync();

    await PickerCacheSweeper(directory: () async => dir).sweep();

    expect(Directory('${dir.path}/$uuid').existsSync(), isFalse);
    expect(scaled.existsSync(), isFalse);
    expect(camera.existsSync(), isFalse);
    expect(cameraBare.existsSync(), isFalse);
    expect(engine.existsSync(), isTrue);
    expect(notes.existsSync(), isTrue);
    expect(jpgOther.existsSync(), isTrue);
    expect(other.existsSync(), isTrue);
  });

  test('a missing directory is not an error', () async {
    final gone = Directory('${dir.path}/gone');
    await PickerCacheSweeper(directory: () async => gone).sweep();
  });
}
