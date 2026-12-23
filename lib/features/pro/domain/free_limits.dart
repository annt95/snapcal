import 'dart:convert';

/// Features gated behind SnapCal Pro (FR-LIM-01).
enum ProFeature { moreScans }

/// THE single gating authority for Pro features. Every gate in the app calls
/// this so future free-tier adjustments land in one place.
bool isAllowed(ProFeature feature, {required bool isPro}) => isPro;

/// Maximum AI meal scans per local day on the free tier (FR-LIM-01..04).
const kFreeScansPerDay = 2;

/// Pro fair use, shown in copy only. The proxy enforces it (its days are UTC);
/// the app never counts Pro scans.
const kProScansPerDay = 8;
const kProScansPerMonth = 150;

/// Maximum calendar days a clock rollback (or westward travel) keeps the
/// high-water counter instead of resetting an implausible future date
/// (FR-LIM-03).
const kMaxClockBackDays = 2;

final _dateKeyPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// Parses a `yyyy-MM-dd` key into UTC midnight, or `null` if malformed.
DateTime? _parseDateKey(String key) {
  final match = _dateKeyPattern.firstMatch(key);
  if (match == null) return null;
  final y = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  final d = int.parse(match.group(3)!);
  final dt = DateTime.utc(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) return null;
  return dt;
}

/// Local calendar date as `yyyy-MM-dd` (hand-padded ASCII digits, never locale digits).
String localDateKey(DateTime localTime) {
  final t = localTime.toLocal();
  final y = t.year.toString().padLeft(4, '0');
  final m = t.month.toString().padLeft(2, '0');
  final d = t.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Daily AI scan counter for free users (FR-LIM-02, FR-LIM-03).
class ScanCounter {
  const ScanCounter({
    required this.date,
    required this.count,
    this.previousCount = 0,
  });

  factory ScanCounter.empty(DateTime localNow) =>
      ScanCounter(date: localDateKey(localNow), count: 0);

  /// Device local date (`yyyy-MM-dd`), tracked as a high-water mark.
  final String date;
  final int count;

  /// Count of the day left behind when [date] advanced, used to block
  /// "forward a day, then back" (FR-LIM-03).
  final int previousCount;

  /// Normalises the counter against [localNow]'s local calendar date
  /// (FR-LIM-03):
  /// 1. Same day: unchanged.
  /// 2. Later day: reset to `(today, 0)` and remember
  ///    `max(count, previousCount)` as [previousCount].
  /// 3. Earlier day by at most [kMaxClockBackDays]: keep [date], merge
  ///    `max(count, previousCount)`, and clear [previousCount].
  /// 4. Earlier day by more than [kMaxClockBackDays]: clamp date to `today`,
  ///    keep `max(count, previousCount)`, and clear [previousCount] (recovers
  ///    at the next real midnight). Unreadable [date] resets to `(today, 0)`.
  /// 5. Negative [count]: reset to `(today, 0)`.
  ScanCounter normalised(DateTime localNow) {
    final t = localNow.toLocal();
    final today = localDateKey(t);
    if (count < 0) {
      return ScanCounter(date: today, count: 0);
    }
    if (date == today) return this;

    final storedUtc = _parseDateKey(date);
    if (storedUtc == null) {
      return ScanCounter(date: today, count: 0);
    }
    final todayUtc = DateTime.utc(t.year, t.month, t.day);
    final daysAhead = storedUtc.difference(todayUtc).inDays;
    final prev = previousCount > 0 ? previousCount : 0;
    final merged = count >= prev ? count : prev;

    if (daysAhead < 0) {
      return ScanCounter(date: today, count: 0, previousCount: merged);
    }
    if (daysAhead <= kMaxClockBackDays) {
      if (merged == count && previousCount == 0) return this;
      return ScanCounter(date: date, count: merged);
    }
    return ScanCounter(date: today, count: merged);
  }

  /// Whether a scan is permitted right now (FR-LIM-04).
  bool canScan(
    DateTime localNow, {
    required bool isPro,
    bool alreadyCounted = false,
    int limit = kFreeScansPerDay,
  }) {
    if (isAllowed(ProFeature.moreScans, isPro: isPro) || alreadyCounted) {
      return true;
    }
    return normalised(localNow).count < limit;
  }

  /// Free scans remaining today (0..[limit]).
  int remaining(DateTime localNow, {int limit = kFreeScansPerDay}) =>
      (limit - normalised(localNow).count).clamp(0, limit);

  /// Returns a counter incremented by 1 for [localNow]'s date.
  ScanCounter incremented(DateTime localNow) {
    final current = normalised(localNow);
    return ScanCounter(
      date: current.date,
      count: current.count + 1,
      previousCount: current.previousCount,
    );
  }

  Map<String, dynamic> toJson() => {
    'date': date,
    'count': count,
    if (previousCount > 0) 'previousCount': previousCount,
  };

  String toJsonString() => jsonEncode(toJson());

  static ScanCounter? tryFromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final date = decoded['date'];
      final count = decoded['count'];
      if (date is! String || count is! int || count < 0) return null;
      final rawPrevious = decoded['previousCount'];
      final previousCount = rawPrevious is int && rawPrevious >= 0
          ? rawPrevious
          : 0;
      return ScanCounter(
        date: date,
        count: count,
        previousCount: previousCount,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ScanCounter &&
      other.date == date &&
      other.count == count &&
      other.previousCount == previousCount;

  @override
  int get hashCode => Object.hash(date, count, previousCount);
}
