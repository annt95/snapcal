import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapcal/features/onboarding/domain/target_rules.dart';

/// Overridden in `main` after `SharedPreferences.getInstance()`.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('override in main'),
);

const kProStatusKey = 'pro_status';
const kScanCounterKey = 'scan_counter';
const kPaywallStatsKey = 'paywall_stats';
const kHideNumbersKey = 'hide_numbers';
const kOnboardingVersionKey = 'onboarding_version';
const kAgeGateKey = 'age_gate';
const kDailyTargetKey = 'daily_target';

/// Bumped when the onboarding steps change enough to ask everyone again.
const kOnboardingVersion = 1;

/// Stored values of [kAgeGateKey]. For someone who says no this is the only
/// thing kept about them.
const kAgeGateAdult = 'adult';
const kAgeGateUnder18 = 'under18';

/// The one place that knows SharedPreferences keys (enforced by
/// `architecture_test.dart`). Feature controllers read/write through this
/// wrapper instead of importing `shared_preferences`.
class AppPrefs {
  const AppPrefs(this._prefs);

  final SharedPreferences _prefs;

  /// ON unless turned off. A stored value of the wrong type is corrupt and
  /// fails closed (OFF, nothing is sent) instead of throwing into the UI.
  bool get paywallStats {
    try {
      return _prefs.getBool(kPaywallStatsKey) ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setPaywallStats(bool value) =>
      _prefs.setBool(kPaywallStatsKey, value);

  /// OFF unless turned on. A stored value of the wrong type is corrupt and
  /// fails closed (numbers hidden): someone who chose to hide them must not
  /// see them come back because a write was damaged.
  bool get hideNumbers {
    try {
      return _prefs.getBool(kHideNumbersKey) ?? false;
    } catch (_) {
      return true;
    }
  }

  Future<bool> setHideNumbers(bool value) =>
      _prefs.setBool(kHideNumbersKey, value);

  /// Fails closed: a damaged value counts as under 18, never as adult.
  AgeGate get ageGate {
    try {
      return switch (_prefs.getString(kAgeGateKey)) {
        null => AgeGate.unanswered,
        kAgeGateAdult => AgeGate.adult,
        _ => AgeGate.under18,
      };
    } catch (_) {
      return AgeGate.under18;
    }
  }

  Future<bool> setAgeGate(AgeGate value) => switch (value) {
    AgeGate.unanswered => _prefs.remove(kAgeGateKey),
    AgeGate.adult => _prefs.setString(kAgeGateKey, kAgeGateAdult),
    AgeGate.under18 => _prefs.setString(kAgeGateKey, kAgeGateUnder18),
  };

  /// 0 when never finished or damaged (onboarding is simply shown again).
  int get onboardingVersion {
    try {
      return _prefs.getInt(kOnboardingVersionKey) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<bool> setOnboardingVersion(int value) =>
      _prefs.setInt(kOnboardingVersionKey, value);

  /// Null when no target is set, or the stored value is damaged or outside
  /// the range a user can type (so a bad value never reaches Home).
  int? get dailyTarget {
    try {
      final value = _prefs.getInt(kDailyTargetKey);
      if (value == null || value < kTargetInputMin || value > kTargetInputMax) {
        return null;
      }
      return value;
    } catch (_) {
      return null;
    }
  }

  Future<bool> setDailyTarget(int? value) => value == null
      ? _prefs.remove(kDailyTargetKey)
      : _prefs.setInt(kDailyTargetKey, value);

  String? get proStatusJson => _prefs.getString(kProStatusKey);
  Future<void> setProStatusJson(String value) =>
      _prefs.setString(kProStatusKey, value);

  String? get scanCounterJson => _prefs.getString(kScanCounterKey);
  Future<void> setScanCounterJson(String value) =>
      _prefs.setString(kScanCounterKey, value);
}

final appPrefsProvider = Provider<AppPrefs>(
  (ref) => AppPrefs(ref.watch(sharedPreferencesProvider)),
);

/// The "Pro screen statistics" switch (FR-TRK-05). ON unless the user turned
/// it off.
class PaywallStatsNotifier extends Notifier<bool> {
  /// Last value confirmed on disk. A failed write puts the switch back here,
  /// never on an optimistic value nobody confirmed.
  late bool _persisted;

  /// Writes run one after another, in call order, so an older write cannot
  /// finish after (and overwrite) a newer one.
  Future<void> _queue = Future<void>.value();
  int _pending = 0;

  @override
  bool build() {
    final stored = ref.watch(appPrefsProvider).paywallStats;
    _persisted = stored;
    return stored;
  }

  /// Shows the new value at once; a failed write puts the switch back on the
  /// persisted value, so it never reads OFF while ON is what is stored. The
  /// rollback waits until no newer call is queued: that call decides the
  /// final state.
  Future<void> set(bool value) async {
    state = value;
    _pending++;
    final write = _queue.then((_) async {
      try {
        if (await ref.read(appPrefsProvider).setPaywallStats(value)) {
          _persisted = value;
        }
      } catch (_) {}
    });
    _queue = write;
    await write;
    if (--_pending == 0 && state != _persisted) {
      try {
        state = _persisted;
      } catch (_) {} // disposed meanwhile: nothing left to show
    }
  }
}

final paywallStatsProvider = NotifierProvider<PaywallStatsNotifier, bool>(
  PaywallStatsNotifier.new,
);

/// The "Hide calorie numbers" switch. OFF unless the user turned it on; same
/// write-ordering and rollback rules as [PaywallStatsNotifier].
class HideNumbersNotifier extends Notifier<bool> {
  late bool _persisted;
  Future<void> _queue = Future<void>.value();
  int _pending = 0;

  @override
  bool build() {
    final stored = ref.watch(appPrefsProvider).hideNumbers;
    _persisted = stored;
    return stored;
  }

  /// Returns false when this write did not reach the disk (the switch is put
  /// back), so the caller can say so.
  Future<bool> set(bool value) async {
    state = value;
    _pending++;
    var ok = false;
    final write = _queue.then((_) async {
      try {
        ok = await ref.read(appPrefsProvider).setHideNumbers(value);
        if (ok) _persisted = value;
      } catch (_) {}
    });
    _queue = write;
    await write;
    if (--_pending == 0 && state != _persisted) {
      try {
        state = _persisted;
      } catch (_) {} // disposed meanwhile: nothing left to show
    }
    return ok;
  }
}

final hideNumbersProvider = NotifierProvider<HideNumbersNotifier, bool>(
  HideNumbersNotifier.new,
);

enum AgeGate { unanswered, adult, under18 }

class OnboardingState {
  const OnboardingState({
    this.ageGate = AgeGate.unanswered,
    this.completedVersion = 0,
    this.target,
  });

  final AgeGate ageGate;

  /// 0 until onboarding is finished; then [kOnboardingVersion].
  final int completedVersion;

  /// Daily calorie target; null = none.
  final int? target;

  bool get blocked => ageGate == AgeGate.under18;
  bool get done =>
      ageGate == AgeGate.adult && completedVersion >= kOnboardingVersion;
}

/// Age answer, onboarding progress and the optional daily target. State
/// changes at once (the router reacts to it); the write follows. A failed
/// write is not retried: the answer holds for this run and onboarding simply
/// shows again next time.
class OnboardingNotifier extends Notifier<OnboardingState> {
  @override
  OnboardingState build() {
    final prefs = ref.watch(appPrefsProvider);
    return OnboardingState(
      ageGate: prefs.ageGate,
      completedVersion: prefs.onboardingVersion,
      target: prefs.dailyTarget,
    );
  }

  /// An under-18 answer is sticky: it can never be changed to adult, in this
  /// session or after a restart (a damaged stored value also reads as under 18).
  Future<void> answerAge({required bool adult}) async {
    if (state.ageGate == AgeGate.under18) return;
    final gate = adult ? AgeGate.adult : AgeGate.under18;
    state = OnboardingState(
      ageGate: gate,
      completedVersion: state.completedVersion,
      target: state.target,
    );
    await _write(() => ref.read(appPrefsProvider).setAgeGate(gate));
  }

  /// Marks onboarding finished, with [target] (null = skipped).
  Future<void> complete({int? target}) async {
    state = OnboardingState(
      ageGate: state.ageGate,
      completedVersion: kOnboardingVersion,
      target: target,
    );
    final prefs = ref.read(appPrefsProvider);
    await _write(() => prefs.setDailyTarget(target));
    await _write(() => prefs.setOnboardingVersion(kOnboardingVersion));
  }

  /// Sets or (null) removes the target after onboarding.
  Future<void> setTarget(int? target) async {
    state = OnboardingState(
      ageGate: state.ageGate,
      completedVersion: state.completedVersion,
      target: target,
    );
    await _write(() => ref.read(appPrefsProvider).setDailyTarget(target));
  }

  Future<void> _write(Future<bool> Function() write) async {
    try {
      await write();
    } catch (_) {}
  }
}

final onboardingProvider =
    NotifierProvider<OnboardingNotifier, OnboardingState>(
      OnboardingNotifier.new,
    );
