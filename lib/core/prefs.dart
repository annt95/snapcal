import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overridden in `main` after `SharedPreferences.getInstance()`.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('override in main'),
);

const kProStatusKey = 'pro_status';
const kScanCounterKey = 'scan_counter';
const kPaywallStatsKey = 'paywall_stats';
const kHideNumbersKey = 'hide_numbers';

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
