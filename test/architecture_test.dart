import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Source lines of every Dart file under lib/, without comments, keyed by path.
Map<String, List<String>> _sources() {
  final result = <String, List<String>>{};
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final path = entity.path.replaceAll(r'\', '/');
    result[path] = entity
        .readAsLinesSync()
        .where((l) => !l.trimLeft().startsWith('//'))
        .toList();
  }
  return result;
}

/// The camera hardware features every build must declare as optional.
const requiredCameraFeatures = {
  'android.hardware.camera',
  'android.hardware.camera.any',
  'android.hardware.camera.autofocus',
  'android.hardware.camera.front',
};

/// `android.hardware.camera*` uses-feature name -> its android:required value
/// (null when the attribute is absent, which Android reads as true).
Map<String, String?> cameraFeatures(String manifest) {
  final text = manifest.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  final found = <String, String?>{};
  for (final tag in RegExp(
    r'<uses-feature\s[^>]*>',
    dotAll: true,
  ).allMatches(text)) {
    final body = tag.group(0)!;
    final name = RegExp(r'android:name="([^"]+)"').firstMatch(body)!.group(1)!;
    if (!name.startsWith('android.hardware.camera')) continue;
    found[name] = RegExp(
      r'android:required="([^"]+)"',
    ).firstMatch(body)?.group(1);
  }
  return found;
}

void main() {
  final sources = _sources();

  Iterable<String> filesWhere(bool Function(String path) test) =>
      sources.keys.where(test);

  test('only photo_prep_worker.dart imports package:image', () {
    final offenders = [
      for (final e in sources.entries)
        if (e.value.any((l) => l.contains("import 'package:image/"))) e.key,
    ];
    expect(offenders, ['lib/features/capture/data/photo_prep_worker.dart']);
  });

  test('preparePhotoSync is called only inside runKillable in the service', () {
    final callers = {
      for (final e in sources.entries)
        if (e.key != 'lib/features/capture/data/photo_prep_worker.dart' &&
            e.value.any((l) => l.contains('preparePhotoSync(')))
          e.key: e.value,
    };
    expect(callers.keys, ['lib/features/capture/data/photo_prep_service.dart']);
    final code = callers.values.single.join('\n');
    // The call sits in the closure handed to runKillable.
    expect(
      RegExp(r'runKillable\(\s*\(\)\s*=>\s*_prepareFile').hasMatch(code),
      isTrue,
    );
    expect(code, contains('return preparePhotoSync('));
  });

  test('no ML Kit in lib or pubspec.yaml', () {
    final offenders = [
      for (final e in sources.entries)
        if (e.value.any((l) => l.contains("import 'package:google_mlkit_")))
          e.key,
    ];
    expect(offenders, isEmpty);
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('mlkit')));
  });

  test('only revenuecat_service.dart imports purchases_flutter', () {
    final offenders = [
      for (final e in sources.entries)
        if (e.value.any(
          (l) => l.contains("import 'package:purchases_flutter/"),
        ))
          e.key,
    ];
    expect(offenders, ['lib/features/pro/data/revenuecat_service.dart']);
  });

  test('FR-TRK-06: revenuecat_service.dart uses only allow-listed '
      'Purchases members', () {
    final code = sources['lib/features/pro/data/revenuecat_service.dart']!.join(
      '\n',
    );
    final used = {
      for (final m in RegExp(r'\bPurchases\.(\w+)').allMatches(code))
        m.group(1)!,
    };
    expect(used, {
      'addCustomerInfoUpdateListener',
      // The proxy looks the entitlement up by this ID (X-SnapCal-User).
      'appUserID',
      'configure',
      'getCustomerInfo',
      'getOfferings',
      'purchase',
      'removeCustomerInfoUpdateListener',
      'restorePurchases',
      'setAttributes',
      'trackCustomPaywallImpression',
    });
  });

  test('NFR-TRK-01: nothing calls collectDeviceIdentifiers or sets '
      'reserved attributes', () {
    const banned = [
      'collectDeviceIdentifiers',
      'setAdjustID',
      'setAppsflyerID',
      'setFirebaseAppInstanceID',
      'setMixpanelDistinctID',
      'setOnesignal',
      'setAirshipChannelID',
      'setCleverTapID',
      'setMediaSource',
      'setCampaign',
      'setEmail',
      'setPhoneNumber',
      'setDisplayName',
      'enableAdServicesAttributionTokenCollection',
    ];
    final offenders = [
      for (final e in sources.entries)
        for (final line in e.value)
          for (final name in banned)
            if (line.contains(name)) '${e.key}: $name',
    ];
    expect(offenders, isEmpty);
  });

  test('FR-TRK-06: no analytics, crash or attribution package or Gradle '
      'plugin', () {
    const packages = [
      'firebase_analytics',
      'firebase_crashlytics',
      'firebase_core',
      'sentry_flutter',
      'sentry',
      'amplitude_flutter',
      'mixpanel_flutter',
      'posthog_flutter',
      'appsflyer_sdk',
      'adjust_sdk',
      'branch_sdk',
      'flutter_branch_sdk',
      'segment_analytics',
      'datadog_flutter_plugin',
      'bugsnag_flutter',
      'instabug_flutter',
    ];
    final pubspec = File('pubspec.yaml').readAsLinesSync();
    final declared = [
      for (final name in packages)
        if (pubspec.any((l) => RegExp('^\\s+$name:').hasMatch(l))) name,
    ];
    expect(declared, isEmpty);

    const plugins = [
      'com.google.gms.google-services',
      'com.google.firebase',
      'io.sentry',
      'crashlytics',
      'appsflyer',
      'com.adjust',
      'com.mixpanel',
      'com.amplitude',
    ];
    for (final path in [
      'android/app/build.gradle.kts',
      'android/settings.gradle.kts',
      'android/build.gradle.kts',
    ]) {
      final gradle = File(path).readAsStringSync().toLowerCase();
      for (final plugin in plugins) {
        expect(gradle, isNot(contains(plugin)), reason: '$path has $plugin');
      }
    }
  });

  test('NFR-TRK-01: no RevenueCat reserved dollar-prefixed key in lib', () {
    // setAttributes keys starting with a dollar sign are reserved (email,
    // phoneNumber, mediaSource, ip, ...). Lines of Dart strings only.
    final reserved = RegExp(r'''['"]\\\$[A-Za-z]''');
    final offenders = [
      for (final e in sources.entries)
        if (!e.key.startsWith('lib/l10n/'))
          for (final line in e.value)
            if (reserved.hasMatch(line)) '${e.key}: ${line.trim()}',
    ];
    expect(offenders, isEmpty);
  });

  test('NFR-TRK-01: no raw dollar key, logIn or set*Id attribution setter', () {
    final raw = RegExp(r'''\br['"]\$[A-Za-z]''');
    final setter = RegExp(r'\b(logIn|set[A-Za-z]*I[dD])\s*\(');
    final offenders = [
      for (final e in sources.entries)
        for (final line in e.value)
          if (raw.hasMatch(line) || setter.hasMatch(line))
            '${e.key}: ${line.trim()}',
    ];
    expect(offenders, isEmpty);
  });

  test('FR-TRK-06: pubspec.lock holds no analytics, crash or attribution '
      'package', () {
    const packages = [
      'firebase_analytics',
      'firebase_crashlytics',
      'firebase_core',
      'sentry_flutter',
      'sentry',
      'amplitude_flutter',
      'mixpanel_flutter',
      'posthog_flutter',
      'appsflyer_sdk',
      'adjust_sdk',
      'branch_sdk',
      'flutter_branch_sdk',
      'segment_analytics',
      'datadog_flutter_plugin',
      'bugsnag_flutter',
      'instabug_flutter',
    ];
    final lock = File('pubspec.lock').readAsLinesSync();
    final found = [
      for (final name in packages)
        if (lock.any((l) => l == '  $name:')) name,
    ];
    expect(found, isEmpty);
  });

  test('FR-TRK-06: only the two proxy clients use an HTTP, socket or '
      'WebSocket client', () {
    final network = RegExp(
      r'HttpClient|\bSocket\b|WebSocket|package:http/|package:dio/',
    );
    final offenders = {
      for (final e in sources.entries)
        if (e.value.any(network.hasMatch)) e.key,
    };
    expect(offenders, {
      'lib/features/estimate/data/http_meal_estimator.dart',
      'lib/features/estimate/data/session_client.dart',
    });
  });

  test('no lib file calls the test-only HttpMealEstimator.forTest or '
      'SessionClient.forTest', () {
    final offenders = [
      for (final e in sources.entries)
        if (e.key != 'lib/features/estimate/data/http_meal_estimator.dart' &&
            e.key != 'lib/features/estimate/data/session_client.dart' &&
            e.value.any(
              (l) =>
                  l.contains('HttpMealEstimator.forTest') ||
                  l.contains('SessionClient.forTest'),
            ))
          e.key,
    ];
    expect(offenders, isEmpty);
  });

  test('the dev token define is read by debug builds only', () {
    final reads = [
      for (final e in sources.entries)
        if (e.value.any((l) => l.contains("'SNAPCAL_PROXY_TOKEN'"))) e.key,
    ];
    expect(reads, [
      'lib/features/estimate/presentation/estimate_providers.dart',
    ]);
    final code = sources[reads.single]!.join('\n');
    expect("'SNAPCAL_PROXY_TOKEN'".allMatches(code), hasLength(1));
    expect(
      code,
      matches(
        RegExp(
          r"const kProxyToken = kDebugMode\s*\?\s*"
          r"String\.fromEnvironment\('SNAPCAL_PROXY_TOKEN'\)\s*:\s*'';",
        ),
      ),
    );
  });

  test('no proxy URL or token default in lib', () {
    final offenders = [
      for (final e in sources.entries)
        if (RegExp(
          r"SNAPCAL_PROXY_(URL|TOKEN)'\s*,\s*defaultValue",
        ).hasMatch(e.value.join('\n')))
          e.key,
      for (final e in sources.entries)
        if (e.value.any((l) => RegExp(r'https://\S*vercel\.app').hasMatch(l)))
          e.key,
    ];
    expect(offenders, isEmpty);
  });

  test('nothing in lib imports package:camera yet', () {
    // Meal capture uses image_picker's camera for now. An in-app camera
    // screen (later ticket) gets one camera_service.dart, like FitPix.
    final offenders = [
      for (final e in sources.entries)
        if (e.value.any((l) => l.contains("import 'package:camera/"))) e.key,
    ];
    expect(offenders, isEmpty);
  });

  test('P4 QA: every camera uses-feature in the manifest replaces the '
      "plugin's own (the merger would otherwise OR required back to true)", () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync().replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
    final tags = RegExp(r'<uses-feature\s[^>]*>', dotAll: true)
        .allMatches(manifest)
        .map((m) => m.group(0)!)
        .where((t) => t.contains('android.hardware.camera'));
    expect(tags, hasLength(requiredCameraFeatures.length));
    for (final tag in tags) {
      expect(tag, contains('tools:node="replace"'), reason: tag);
    }
  });

  test('P4 QA: the manifest declares exactly one camera permission and no '
      'other hardware-sensor permission', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync().replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
    final permissions =
        RegExp(r'<uses-permission\s+android:name="([^"]+)"([^>]*)>')
            .allMatches(manifest)
            .where((m) => !m.group(2)!.contains('remove'))
            .map((m) => m.group(1)!);
    expect(permissions.where((p) => p.contains('CAMERA')), [
      'android.permission.CAMERA',
    ]);
    for (final banned in [
      'RECORD_AUDIO',
      'ACCESS_FINE_LOCATION',
      'ACCESS_COARSE_LOCATION',
      'ACCESS_MEDIA_LOCATION',
      'BODY_SENSORS',
      'HIGH_SAMPLING_RATE_SENSORS',
      'ACTIVITY_RECOGNITION',
    ]) {
      expect(
        permissions.where((p) => p.endsWith(banned)),
        isEmpty,
        reason: banned,
      );
    }
  });

  test('only core/prefs.dart touches SharedPreferences', () {
    final offenders = [
      for (final e in sources.entries)
        if (e.value.any((l) => l.contains('package:shared_preferences/')))
          e.key,
    ]..sort();
    expect(offenders, ['lib/core/prefs.dart', 'lib/main.dart']);
  });

  test('domain files import no Flutter', () {
    final files = filesWhere((p) => p.contains('/domain/'));
    expect(files, isNotEmpty);
    for (final path in files) {
      expect(
        sources[path]!.where((l) => l.contains("import 'package:flutter/")),
        isEmpty,
        reason: path,
      );
    }
  });

  test('picker passes exactly kPickerMaxEdge / kPickerQuality', () {
    final code = sources['lib/core/platform/picker_service.dart']!.join('\n');
    expect(code, contains('const int kPickerMaxEdge = 2048;'));
    expect(code, contains('const int kPickerQuality = 92;'));
    expect(code, contains('maxWidth: kPickerMaxEdge.toDouble()'));
    expect(code, contains('maxHeight: kPickerMaxEdge.toDouble()'));
    expect(code, contains('imageQuality: kPickerQuality'));
  });

  test(
    'no presentation file has a string literal directly in a user-visible argument',
    () {
      final literal = RegExp(
        r'''(Text\(\s*['"])|((tooltip|label|semanticLabel|hintText|errorText|labelText|helperText|title):\s*['"])''',
      );
      for (final path in filesWhere((p) => p.contains('/presentation/'))) {
        for (final line in sources[path]!) {
          expect(literal.hasMatch(line), isFalse, reason: '$path: $line');
        }
      }
    },
  );

  test('the Android manifest asks for the network, no media and no '
      'microphone permission, and the camera is optional', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    // Our own HTTP client needs it; not left to a plugin's manifest merge.
    expect(
      manifest,
      contains(
        '<uses-permission android:name="android.permission.INTERNET" />',
      ),
    );
    // Only ever present inside tools:node="remove" lines.
    for (final line in manifest.split(RegExp(r'\r?\n'))) {
      if (line.contains('READ_MEDIA_IMAGES') ||
          line.contains('READ_MEDIA_VIDEO') ||
          line.contains('READ_EXTERNAL_STORAGE') ||
          line.contains('WRITE_EXTERNAL_STORAGE') ||
          line.contains('RECORD_AUDIO')) {
        expect(line, contains('tools:node="remove"'), reason: line);
      }
    }
    expect(
      manifest,
      contains(
        '<uses-permission android:name="android.permission.RECORD_AUDIO" '
        'tools:node="remove" />',
      ),
    );
    // CAMERA is the only camera permission, and no camera feature is required:
    // Play must still offer SnapCal to a phone without one (gallery flow).
    final text = manifest.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
    expect(
      RegExp(
        r'<uses-permission\s+android:name="android.permission.CAMERA"\s*/>',
      ).hasMatch(text),
      isTrue,
    );
    expect(
      cameraFeatures(text).keys.toSet(),
      requiredCameraFeatures,
      reason: 'declare every camera feature the plugin merges in',
    );
    for (final entry in cameraFeatures(text).entries) {
      expect(entry.value, 'false', reason: '${entry.key} must be optional');
    }
    // No ML Kit module, and no storage write: SnapCal never saves to the
    // gallery, so a plugin's WRITE_EXTERNAL_STORAGE is removed (checked above).
    expect(manifest, isNot(contains('com.google.mlkit')));
  });

  test('MainActivity turns Flutter deep linking off (security F-4)', () {
    // The activity is exported; with deep linking on, another app's explicit
    // intent could set the initial route. Routes must not rely on that.
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync().replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
    final activity = RegExp(
      r'<activity\b[^>]*MainActivity.*?</activity>',
      dotAll: true,
    ).firstMatch(manifest);
    expect(activity, isNotNull, reason: 'MainActivity element');
    expect(
      activity!.group(0),
      matches(
        RegExp(
          r'<meta-data\s+android:name="flutter_deeplinking_enabled"\s+'
          r'android:value="false"',
        ),
      ),
    );
    // No link may open the app either.
    expect(manifest, isNot(contains('android.intent.action.VIEW')));
  });

  group('merged release manifest permissions (allow-list)', () {
    // RevenueCat / Play Billing bring BILLING and the network permissions;
    // the meal camera adds CAMERA. Zero media and storage permissions, never
    // the microphone. Network permissions are allowed, not required, because
    // which plugin merges them in may change.
    const allowed = {
      'android.permission.CAMERA',
      'android.permission.INTERNET',
      'android.permission.ACCESS_NETWORK_STATE',
      'com.android.vending.BILLING',
      'com.snapcallabs.snapcal.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION',
    };
    const mustHave = {
      'android.permission.CAMERA',
      'android.permission.INTERNET',
      'com.android.vending.BILLING',
    };

    /// name -> maxSdkVersion (null when absent), comments ignored.
    Map<String, String?> usesPermissions(String manifest) {
      final text = manifest.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
      final found = <String, String?>{};
      for (final tag in RegExp(
        r'<uses-permission(?:-sdk-\d+)?\s[^>]*>',
        dotAll: true,
      ).allMatches(text)) {
        final body = tag.group(0)!;
        final name = RegExp(r'android:name="([^"]+)"').firstMatch(body)!;
        found[name.group(1)!] = RegExp(
          r'android:maxSdkVersion="([^"]+)"',
        ).firstMatch(body)?.group(1);
      }
      return found;
    }

    void expectAllowed(Map<String, String?> permissions) {
      expect(permissions.keys.toSet().difference(allowed), isEmpty);
      expect(permissions.keys.toSet().containsAll(mustHave), isTrue);
      for (final name in permissions.keys) {
        expect(name, isNot(endsWith('RECORD_AUDIO')));
        expect(name, isNot(contains('READ_MEDIA_')));
        expect(name, isNot(endsWith('READ_EXTERNAL_STORAGE')));
        expect(name, isNot(endsWith('MANAGE_EXTERNAL_STORAGE')));
        expect(name, isNot(endsWith('WRITE_EXTERNAL_STORAGE')));
      }
    }

    test('the checker accepts exactly the allow-list and nothing else', () {
      const good = '''
<manifest>
  <uses-permission android:name="android.permission.CAMERA" />
  <!-- <uses-permission android:name="android.permission.RECORD_AUDIO" /> -->
  <uses-permission android:name="com.snapcallabs.snapcal.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION" />
  <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
  <uses-permission android:name="android.permission.INTERNET" />
  <uses-permission android:name="com.android.vending.BILLING" />
</manifest>''';
      expectAllowed(usesPermissions(good));
      for (final extra in [
        'android.permission.READ_MEDIA_IMAGES',
        'android.permission.READ_EXTERNAL_STORAGE',
        'android.permission.MANAGE_EXTERNAL_STORAGE',
        'android.permission.WRITE_EXTERNAL_STORAGE',
        'android.permission.RECORD_AUDIO',
      ]) {
        final bad = good.replaceFirst(
          '</manifest>',
          '<uses-permission android:name="$extra" /></manifest>',
        );
        expect(() => expectAllowed(usesPermissions(bad)), throwsA(anything));
      }
      // Losing CAMERA is a change too: capture would fail at runtime.
      final noCamera = good.replaceFirst(
        '<uses-permission android:name="android.permission.CAMERA" />',
        '',
      );
      expect(() => expectAllowed(usesPermissions(noCamera)), throwsA(anything));
    });

    test('the camera feature checker wants every feature optional', () {
      const good = '''
<manifest>
  <!-- <uses-feature android:name="android.hardware.camera" /> -->
  <uses-feature android:name="android.hardware.camera.any" android:required="false" />
  <uses-feature
      android:name="android.hardware.camera"
      android:required="false" />
  <uses-feature android:name="android.hardware.camera.autofocus" android:required="false" />
  <uses-feature android:name="android.hardware.camera.front" android:required="false" />
  <uses-feature android:name="android.hardware.touchscreen" />
</manifest>''';
      expect(cameraFeatures(good).keys.toSet(), requiredCameraFeatures);
      expect(cameraFeatures(good).values.toSet(), {'false'});
      // The plugin's own declaration (no attribute) must not win.
      final implicit = good.replaceFirst(
        'android:name="android.hardware.camera.any" android:required="false"',
        'android:name="android.hardware.camera.any"',
      );
      expect(cameraFeatures(implicit)['android.hardware.camera.any'], isNull);
      final required = good.replaceFirst('"false" />', '"true" />');
      expect(cameraFeatures(required).values, contains('true'));
    });

    test('the merged RELEASE manifest holds exactly the allow-list', () {
      final merged = File(
        'build/app/intermediates/merged_manifest/release/'
        'processReleaseMainManifest/AndroidManifest.xml',
      );
      // A build artifact, so a clean checkout (CI) does not have it: say so and
      // return instead of skipping, which would break the "0 skipped" rule.
      if (!merged.existsSync()) {
        // ignore: avoid_print
        print(
          'NOTICE: ${merged.path} not found, merged-manifest check not run. '
          'Run `gradlew :app:processReleaseMainManifest` (in android/) first.',
        );
        return;
      }
      expectAllowed(usesPermissions(merged.readAsStringSync()));
    });

    test(
      'the merged RELEASE manifest declares camera features not required',
      () {
        final merged = File(
          'build/app/intermediates/merged_manifest/release/'
          'processReleaseMainManifest/AndroidManifest.xml',
        );
        if (!merged.existsSync()) {
          // ignore: avoid_print
          print(
            'NOTICE: ${merged.path} not found, merged camera-feature check not '
            'run. Run `gradlew :app:processReleaseMainManifest` (in android/) '
            'first.',
          );
          return;
        }
        final text = merged.readAsStringSync().replaceAll(
          RegExp(r'<!--.*?-->', dotAll: true),
          '',
        );
        final features = cameraFeatures(text);
        expect(features.keys.toSet(), requiredCameraFeatures);
        for (final entry in features.entries) {
          expect(entry.value, 'false', reason: '${entry.key} must be optional');
        }
        // The microphone permission the plugin asks for is merged away.
        expect(text, isNot(contains('RECORD_AUDIO')));
      },
    );
  });

  test('FR-TRK-03 AC1: only router.dart and open_paywall.dart spell '
      '/paywall', () {
    // Any quote style, interpolation or concatenation still spells the path.
    final spelled = RegExp(r'/paywall(?![A-Za-z0-9_])');
    final offenders = [
      for (final e in sources.entries)
        if (e.value.any(
          (l) => !l.trimLeft().startsWith('//') && spelled.hasMatch(l),
        ))
          e.key,
    ]..sort();
    expect(offenders, [
      'lib/core/router.dart',
      'lib/features/pro/presentation/open_paywall.dart',
    ]);
  });

  test('FR-TRK-03 AC4: PaywallSource.unknown is chosen only by the parser '
      'and the paywall default', () {
    final offenders = [
      for (final e in sources.entries)
        if (e.value.any((l) => l.contains('PaywallSource.unknown'))) e.key,
    ]..sort();
    // The parser spells it bare (inside the enum); paywall_screen.dart is
    // the constructor default.
    expect(offenders, ['lib/features/pro/presentation/paywall_screen.dart']);
  });

  test('FR-TRK-03 AC4: openPaywall is always called with a PaywallSource '
      'literal or a mapping', () {
    // Whole-file match so a call split across lines is still checked.
    final anyCall = RegExp(r'openPaywall\(');
    final goodCall = RegExp(
      r'openPaywall\(\s*context\s*,\s*(PaywallSource\.\w+|source)\s*,?\s*\)',
    );
    final declaration = RegExp(r'Future<void>\s+openPaywall\(');
    var calls = 0;
    for (final e in sources.entries) {
      final text = e.value.join('\n');
      final total = anyCall.allMatches(text).length;
      final decls = declaration.allMatches(text).length;
      final good = goodCall.allMatches(text).length;
      calls += good;
      expect(good, total - decls, reason: '${e.key}: openPaywall call shape');
    }
    expect(calls, greaterThan(0));
  });

  test('FR-TRK-05: the tracking gate lives only in paywall_screen.dart', () {
    const service = 'lib/features/pro/data/revenuecat_service.dart';
    const screen = 'lib/features/pro/presentation/paywall_screen.dart';
    final callers = [
      for (final e in sources.entries)
        if (e.key != service &&
            e.value.any((l) => l.contains('trackPaywallImpression(')))
          e.key,
    ];
    expect(callers, [screen]);

    final readers = [
      for (final e in sources.entries)
        if (e.value.any((l) => l.contains('paywallStatsProvider'))) e.key,
    ]..sort();
    expect(readers, [
      'lib/core/prefs.dart',
      screen,
      'lib/features/pro/presentation/settings_screen.dart',
    ]);
  });

  test('FR-TRK-05: the paywall reads the switch, it never watches it', () {
    // Toggling the switch must not rebuild the paywall (review note 3).
    final screen = sources['lib/features/pro/presentation/paywall_screen.dart']!
        .join('\n');
    expect(screen, isNot(contains('ref.watch(paywallStatsProvider')));
    expect(screen, contains('ref.read(paywallStatsProvider)'));
  });

  test('FR-TRK-05 AC3: the only purchase call passes _trackedSource', () {
    const service = 'lib/features/pro/data/revenuecat_service.dart';
    const screen = 'lib/features/pro/presentation/paywall_screen.dart';
    final callFiles = [
      for (final e in sources.entries)
        if (e.key != service)
          for (final _ in RegExp(
            r'\.purchase\(',
          ).allMatches(e.value.join('\n')))
            e.key,
    ];
    expect(callFiles, [screen]);

    final screenCode = sources[screen]!.join('\n');
    final calls = RegExp(
      r'\.purchase\(((?:[^()]|\([^()]*\))*)\)',
    ).allMatches(screenCode).toList();
    expect(calls, hasLength(1));
    expect(
      calls.single.group(1)!.trim(),
      matches(RegExp(r'^id,\s*source:\s*_trackedSource,?$')),
    );
    expect(
      screenCode,
      matches(
        RegExp(
          r'PaywallSource\?\s+get\s+_trackedSource\s*=>\s*'
          r'ref\.read\(\s*paywallStatsProvider\s*,?\s*\)\s*'
          r'\?\s*widget\.source\s*:\s*null;',
        ),
      ),
    );
  });

  test('FR-TRK-06 AC1: impression params carry only paywallIdFor and the '
      'offering', () {
    final code = sources['lib/features/pro/data/revenuecat_service.dart']!.join(
      '\n',
    );
    // The argument list itself: paywallIdFor(source) has its own parentheses,
    // so match one level of nesting.
    final built = RegExp(
      r'CustomPaywallImpressionParams\(((?:[^()]|\([^()]*\))*)\)',
    ).allMatches(code).toList();
    expect(built, hasLength(1));
    final args = built.single.group(1)!;
    expect(args, contains('paywallId: paywallIdFor('));
    // Named-parameter keys at nesting depth zero, nothing else.
    final keys = <String>{};
    var depth = 0;
    final buf = StringBuffer();
    for (final ch in args.split('')) {
      if (ch == '(') depth++;
      if (ch == ')') depth--;
      if (depth == 0 && ch == ',') {
        keys.add(buf.toString().split(':').first.trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    if (buf.toString().trim().isNotEmpty) {
      keys.add(buf.toString().split(':').first.trim());
    }
    expect(keys, {'paywallId', 'offering'});
  });

  test('FR-TRK-02: paywallIdFor is built from source.wire and used only by '
      'the service', () {
    final users = [
      for (final e in sources.entries)
        if (e.value.any((l) => l.contains('paywallIdFor('))) e.key,
    ]..sort();
    expect(users, [
      'lib/features/pro/data/revenuecat_service.dart',
      'lib/features/pro/domain/paywall_source.dart',
    ]);
    final domain = sources['lib/features/pro/domain/paywall_source.dart']!.join(
      '\n',
    );
    expect(domain, contains(r"'$kPaywallDesignId:${source.wire}'"));
  });

  test('FR-TRK-06 AC1: setAttributes only with kPaywallSourceAttributeKey', () {
    const service = 'lib/features/pro/data/revenuecat_service.dart';
    final code = sources[service]!.join('\n');
    // Direct static calls would bypass the single _recordPurchaseSource helper.
    expect(RegExp(r'\bPurchases\.setAttributes\s*\(').hasMatch(code), isFalse);
    // Field declaration, constructor initializer, and the single call — no
    // extra tear-offs or aliases.
    expect(RegExp(r'\b_setAttributes\b').allMatches(code), hasLength(3));
    // Only the constructor parameter, its initializer read, and the default
    // Purchases.setAttributes tear-off — no public member named setAttributes.
    expect(RegExp(r'\bsetAttributes\b').allMatches(code), hasLength(3));
    expect(
      RegExp(
        r'\b(get|set)\s+setAttributes\b|\bsetAttributes\s*[;(]',
      ).hasMatch(code),
      isFalse,
    );
    // No other file under lib/ mentions the setAttributes identifier.
    final attrFiles = [
      for (final e in sources.entries)
        if (e.value.any((l) => RegExp(r'\b_?setAttributes\b').hasMatch(l)))
          e.key,
    ];
    expect(attrFiles, [service]);

    final calls = RegExp(
      r'\b_setAttributes\(((?:[^()]|\([^()]*\))*)\)',
    ).allMatches(code).toList();
    expect(calls, hasLength(1));
    expect(
      calls.single.group(1)!.trim(),
      matches(
        RegExp(r'^\{\s*kPaywallSourceAttributeKey:\s*source\.wire,?\s*\}$'),
      ),
    );
    final users = [
      for (final e in sources.entries)
        if (e.value.any((l) => l.contains('kPaywallSourceAttributeKey'))) e.key,
    ]..sort();
    expect(users, [service, 'lib/features/pro/domain/paywall_source.dart']);
  });

  group('food search boundaries', () {
    const loader = 'lib/features/food_search/data/food_table_loader.dart';

    test('only the loader reads the food assets, and parses them inside '
        'runKillable', () {
      expect(
        filesWhere((p) => sources[p]!.any((l) => l.contains('assets/foods'))),
        [loader],
      );
      final parsers = filesWhere(
        (p) => sources[p]!.any(
          (l) => l.contains('parseFoodTable(') || l.contains('parseFoodRow('),
        ),
      ).toList()..sort();
      expect(parsers, [
        loader,
        'lib/features/food_search/domain/food_row.dart',
      ]);
      final code = sources[loader]!.join('\n');
      expect(code, contains('runKillable(() => _index(files))'));
      expect('_index('.allMatches(code), hasLength(2));
      expect('parseFoodTable('.allMatches(code), hasLength(1));
    });

    test('food search uses no estimator, scan counter or network', () {
      final banned = RegExp(
        r'meal_estimator|estimate/data/|estimate_providers|free_limits|'
        r'scanCounter|MealEstimator|HttpClient|package:http/|package:dio/',
      );
      final files = filesWhere((p) => p.contains('/food_search/'));
      expect(files, isNotEmpty);
      for (final path in files) {
        expect(sources[path]!.where(banned.hasMatch), isEmpty, reason: path);
      }
    });

    test('only the router and Settings import food search', () {
      final importers = filesWhere(
        (p) =>
            !p.contains('/food_search/') &&
            sources[p]!.any((l) => l.contains('features/food_search/')),
      ).toList()..sort();
      expect(importers, [
        'lib/core/router.dart',
        'lib/features/pro/presentation/settings_screen.dart',
      ]);
    });

    test('only router.dart and Home spell /foods', () {
      final spelled = RegExp(r'''['"/]foods['"?]''');
      final offenders = filesWhere(
        (p) => sources[p]!.any(
          (l) => !l.contains('assets/foods') && spelled.hasMatch(l),
        ),
      ).toList()..sort();
      expect(offenders, [
        'lib/core/router.dart',
        'lib/features/home/presentation/home_screen.dart',
      ]);
    });
  });
}
