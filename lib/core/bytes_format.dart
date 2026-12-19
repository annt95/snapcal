import 'package:intl/intl.dart';

const _nbsp = '\u00A0';

/// SI units (1 KB = 1000 B), matching Android's own file-size display.
/// Below 1000: "999 B"; below 999 500: "312 KB"; otherwise "1.2 MB".
String formatBytes(int bytes, String locale) {
  if (bytes < 1000) {
    return '${NumberFormat.decimalPattern(locale).format(bytes)}${_nbsp}B';
  }
  if (bytes < 999500) {
    return '${NumberFormat.decimalPattern(locale).format((bytes / 1000).round())}${_nbsp}KB';
  }
  final mb = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: 1,
  ).format(bytes / 1000000);
  return '$mb${_nbsp}MB';
}

/// Rounded percent change, e.g. -93, 0, 12.
int percentChange(int before, int after) {
  if (before == 0) return 0;
  return ((after - before) / before * 100).round();
}

/// "−93" (U+2212 minus), "+12" or "0", with digits per locale.
String formatPercentChange(int before, int after, String locale) {
  final change = percentChange(before, after);
  final digits = NumberFormat.decimalPattern(locale).format(change.abs());
  if (change < 0) return '−$digits';
  if (change > 0) return '+$digits';
  return digits;
}
