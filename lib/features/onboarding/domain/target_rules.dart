/// SnapCal never suggests a daily target below this (AGENTS.md, responsible
/// design). A user may still type a lower one, after a caution and an explicit
/// confirm; it is never praised or encouraged.
const kMinSuggestedTargetKcal = 1200;

/// Sanity limits for what can be typed, not advice.
const kTargetInputMin = 500;
const kTargetInputMax = 10000;

/// The chips offered as starting points. All at or above
/// [kMinSuggestedTargetKcal] (asserted by test).
const kTargetPresets = [1600, 1800, 2000, 2200, 2500];

enum TargetCheck { none, invalid, outOfRange, needsConfirmation, ok }

/// The single authority for a typed daily target (onboarding and Settings both
/// call it). An empty input means "no target". Spaces, `.` and `,` are
/// stripped first, so "2,000", "2.000" and "2 000" all read as 2000.
TargetCheck checkTarget(String input) {
  final value = parseTarget(input);
  if (input.trim().isEmpty) return TargetCheck.none;
  if (value == null) {
    // Digits only, but too long to be a number we accept.
    return _digitsOnly(input) ? TargetCheck.outOfRange : TargetCheck.invalid;
  }
  if (value < kTargetInputMin || value > kTargetInputMax) {
    return TargetCheck.outOfRange;
  }
  if (value < kMinSuggestedTargetKcal) return TargetCheck.needsConfirmation;
  return TargetCheck.ok;
}

/// The whole number typed, or null when the input is empty, not a whole
/// number, or too large to hold.
int? parseTarget(String input) {
  final cleaned = _clean(input);
  if (!RegExp(r'^\d{1,9}$').hasMatch(cleaned)) return null;
  return int.parse(cleaned);
}

String _clean(String input) => input.replaceAll(RegExp(r'[\s.,]'), '');

bool _digitsOnly(String input) => RegExp(r'^\d+$').hasMatch(_clean(input));
