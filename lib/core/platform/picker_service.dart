// ignore_for_file: depend_on_referenced_packages
// image_picker_android is a transitive dependency of the approved image_picker.
// The Photo Picker switch only exists there (FitPix plan D5).
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart'
    show ImagePickerPlatform;

/// image_picker defaults to the legacy document intent. Turn on the system
/// Photo Picker (no permission needed). Call before the first pick.
void enableAndroidPhotoPicker() {
  final platform = ImagePickerPlatform.instance;
  if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
}

/// Passing any of maxWidth / maxHeight / imageQuality makes image_picker_android
/// decode the photo natively (HEIC included, which package:image cannot read)
/// and write a JPEG of at most this many pixels on a side. The isolate then
/// shrinks it to the upload size; decoding a 50 MP original in Dart would risk
/// out-of-memory on low-end phones.
const int kPickerMaxEdge = 2048;
const int kPickerQuality = 92;

/// Where a meal photo comes from.
enum MealPhotoSource { camera, gallery }

class PickerService {
  const PickerService();

  /// One meal photo as a JPEG of at most [kPickerMaxEdge] px (final shrinking
  /// and metadata stripping happen in the photo-prep isolate). Returns the file
  /// path, or null when the user cancelled or the picker failed.
  Future<String?> pickMealPhoto(MealPhotoSource source) async {
    final imageSource = switch (source) {
      MealPhotoSource.camera => ImageSource.camera,
      MealPhotoSource.gallery => ImageSource.gallery,
    };
    try {
      final file = await ImagePicker().pickImage(
        source: imageSource,
        maxWidth: kPickerMaxEdge.toDouble(),
        maxHeight: kPickerMaxEdge.toDouble(),
        imageQuality: kPickerQuality,
      );
      return file?.path;
    } on PlatformException {
      return null;
    }
  }
}

final pickerServiceProvider = Provider<PickerService>(
  (ref) => const PickerService(),
);
