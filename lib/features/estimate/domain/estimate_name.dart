import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';

// Control characters, bidi overrides / isolates and zero-width characters: a
// name from the model is shown in the UI and stored, so none of these may
// reorder or hide text around it.
final _unsafe = RegExp(
  r'[\u0000-\u001F\u007F-\u009F\u200B-\u200D\u202A-\u202E\u2066-\u2069\uFEFF]',
);

/// Strips unsafe characters, trims, and cuts to [kMaxNameLength] Unicode code
/// points (never inside a surrogate pair). Empty means nothing usable is left.
String cleanItemName(String name) {
  final runes = name.replaceAll(_unsafe, '').trim().runes;
  if (runes.length <= kMaxNameLength) return String.fromCharCodes(runes).trim();
  return String.fromCharCodes(runes.take(kMaxNameLength)).trimRight();
}
