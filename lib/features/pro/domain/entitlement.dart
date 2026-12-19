import 'dart:convert';

/// RevenueCat entitlement identifier for SnapCal Pro (FR-ENT-01).
const kProEntitlementId = 'pro';

/// Offline grace period after a subscription's [ProStatus.expiresAt] (FR-ENT-02, OQ-N6).
const kOfflineGracePeriod = Duration(hours: 72);

/// Allowed backward clock drift (e.g. NTP adjustment) before an expiring
/// cached entitlement is treated as rolled back (FR-ENT-02, FPX-04k).
const kClockRollbackTolerance = Duration(minutes: 5);

/// Minimum advance in [ProStatus.seenAt] before the cache is rewritten to
/// storage (FR-ENT-02, FPX-04k).
const kSeenAtPersistThreshold = Duration(minutes: 1);

/// Cached snapshot of the user's Pro entitlement (FR-ENT-02).
class ProStatus {
  ProStatus({
    required this.isPro,
    this.expiresAt,
    required this.checkedAt,
    DateTime? seenAt,
    this.planId,
    this.willRenew = false,
  }) : seenAt = seenAt ?? checkedAt;

  final bool isPro;

  /// UTC expiration time; `null` for lifetime Pro or free users.
  final DateTime? expiresAt;

  /// UTC timestamp of the last verified fetch.
  final DateTime checkedAt;

  /// Persisted high-water UTC wall time observed while this cache was in
  /// place; defaults to [checkedAt] (FR-ENT-02, FPX-04k).
  final DateTime seenAt;

  /// Optional store product identifier (used for display in Settings).
  final String? planId;

  /// Whether the subscription is set to auto-renew (used for Settings).
  final bool willRenew;

  /// Returns a copy with [seenAt] updated to UTC.
  ProStatus withSeenAt(DateTime seenAt) => ProStatus(
    isPro: isPro,
    expiresAt: expiresAt,
    checkedAt: checkedAt,
    seenAt: seenAt.toUtc(),
    planId: planId,
    willRenew: willRenew,
  );

  Map<String, dynamic> toJson() => {
    'isPro': isPro,
    'expiresAt': expiresAt?.toUtc().toIso8601String(),
    'checkedAt': checkedAt.toUtc().toIso8601String(),
    'seenAt': seenAt.toUtc().toIso8601String(),
    'planId': planId,
    'willRenew': willRenew,
  };

  String toJsonString() => jsonEncode(toJson());

  /// Returns `null` if [raw] is null, empty, or malformed.
  static ProStatus? tryFromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final isPro = decoded['isPro'];
      final checkedRaw = decoded['checkedAt'];
      if (isPro is! bool || checkedRaw is! String) return null;
      final checkedAt = DateTime.tryParse(checkedRaw);
      if (checkedAt == null) return null;
      final expiresRaw = decoded['expiresAt'];
      DateTime? expiresAt;
      if (expiresRaw != null) {
        if (expiresRaw is! String) return null;
        expiresAt = DateTime.tryParse(expiresRaw);
        if (expiresAt == null) return null;
      }
      final seenRaw = decoded['seenAt'];
      final seenAt = seenRaw is String ? DateTime.tryParse(seenRaw) : null;
      final planId = decoded['planId'];
      final willRenew = decoded['willRenew'];
      return ProStatus(
        isPro: isPro,
        expiresAt: expiresAt?.toUtc(),
        checkedAt: checkedAt.toUtc(),
        seenAt: seenAt?.toUtc(),
        planId: planId is String ? planId : null,
        willRenew: willRenew is bool ? willRenew : false,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ProStatus &&
      other.isPro == isPro &&
      other.expiresAt == expiresAt &&
      other.checkedAt == checkedAt &&
      other.seenAt == seenAt &&
      other.planId == planId &&
      other.willRenew == willRenew;

  @override
  int get hashCode =>
      Object.hash(isPro, expiresAt, checkedAt, seenAt, planId, willRenew);
}

/// THE single offline entitlement rule (FR-ENT-02):
/// Pro iff `cached != null && cached.isPro && (expiresAt == null || (now >= max(checkedAt, seenAt) - 5m && now < expiresAt + 72h))`.
bool isProOffline(ProStatus? cached, DateTime now) {
  if (cached == null || !cached.isPro) return false;
  final expiresAt = cached.expiresAt;
  if (expiresAt == null) return true;
  final nowUtc = now.toUtc();
  final checkedUtc = cached.checkedAt.toUtc();
  final seenUtc = cached.seenAt.toUtc();
  final highWater = seenUtc.isAfter(checkedUtc) ? seenUtc : checkedUtc;
  if (nowUtc.isBefore(highWater.subtract(kClockRollbackTolerance))) {
    return false;
  }
  return nowUtc.isBefore(expiresAt.toUtc().add(kOfflineGracePeriod));
}
