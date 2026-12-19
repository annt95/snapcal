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

/// Where a meal photo comes from.
enum MealPhotoSource { camera, gallery }

class PickerService {
  const PickerService();

  /// One meal photo, original bytes: no maxWidth, maxHeight or imageQuality
  /// (downscaling for upload happens later, in one place). Returns the file
  /// path, or null when the user cancelled or the picker failed.
  Future<String?> pickMealPhoto(MealPhotoSource source) async {
    final imageSource = switch (source) {
      MealPhotoSource.camera => ImageSource.camera,
      MealPhotoSource.gallery => ImageSource.gallery,
    };
    try {
      final file = await ImagePicker().pickImage(source: imageSource);
      return file?.path;
    } on PlatformException {
      return null;
    }
  }
}

final pickerServiceProvider = Provider<PickerService>(
  (ref) => const PickerService(),
);
