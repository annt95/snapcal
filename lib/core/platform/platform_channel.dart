import 'package:flutter/services.dart';

/// The one channel `MainActivity` answers on (no plugins for these calls):
/// `openUrl`, `integrityToken` and `saveDocument`.
const platformChannel = MethodChannel('snapcal/platform');
