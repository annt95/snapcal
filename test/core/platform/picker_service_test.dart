// ignore_for_file: depend_on_referenced_packages
// image_picker_platform_interface is a transitive dependency of the approved
// image_picker; the fake platform below can only be built from it.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:snapcal/core/platform/picker_service.dart';

class _FakePlatform extends ImagePickerPlatform {
  XFile? file;
  Object? error;
  final sources = <ImageSource>[];
  final options = <ImagePickerOptions>[];

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    sources.add(source);
    this.options.add(options);
    if (error != null) throw error!;
    return file;
  }
}

void main() {
  late _FakePlatform platform;
  late ImagePickerPlatform original;

  setUp(() {
    original = ImagePickerPlatform.instance;
    platform = _FakePlatform();
    ImagePickerPlatform.instance = platform;
  });
  tearDown(() => ImagePickerPlatform.instance = original);

  group('pickMealPhoto', () {
    test('camera and gallery map to the matching picker source', () async {
      await const PickerService().pickMealPhoto(MealPhotoSource.camera);
      await const PickerService().pickMealPhoto(MealPhotoSource.gallery);
      expect(platform.sources, [ImageSource.camera, ImageSource.gallery]);
    });

    test('asks for the original bytes (no resize, no re-encode)', () async {
      await const PickerService().pickMealPhoto(MealPhotoSource.gallery);
      final options = platform.options.single;
      expect(options.maxWidth, isNull);
      expect(options.maxHeight, isNull);
      expect(options.imageQuality, isNull);
    });

    test('returns the picked path', () async {
      platform.file = XFile('/cache/meal.jpg');
      final path = await const PickerService().pickMealPhoto(
        MealPhotoSource.camera,
      );
      expect(path, '/cache/meal.jpg');
    });

    test('a cancelled picker is null', () async {
      final path = await const PickerService().pickMealPhoto(
        MealPhotoSource.gallery,
      );
      expect(path, isNull);
    });

    test('a platform error is null, not a crash', () async {
      platform.error = PlatformException(code: 'already_active');
      final path = await const PickerService().pickMealPhoto(
        MealPhotoSource.camera,
      );
      expect(path, isNull);
    });
  });
}
