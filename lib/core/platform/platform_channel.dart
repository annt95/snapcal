import 'package:flutter/services.dart';

/// The one channel `MainActivity` answers on (no plugins for these calls):
/// `openUrl` and `integrityToken`.
const platformChannel = MethodChannel('snapcal/platform');
