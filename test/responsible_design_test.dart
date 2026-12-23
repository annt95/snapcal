import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Responsible-design guards (AGENTS.md, plan section 1.5): ranges only, no
/// shame words, no alarm colours around food.
void main() {
  // Purchase-failure keys talk about payments, not about food.
  const allowed = {'paywallPurchaseFailed', 'paywallRestoreFailed'};
  final banned = RegExp(
    r'\bbad\b|cheat|guilt|\bfail(ed)?\b|over budget|exceed|too much|streak|reward|badge',
    caseSensitive: false,
  );

  test('English strings contain no shame, scoring or streak words', () {
    final arb =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    final offenders = <String>[];
    for (final e in arb.entries) {
      final value = e.value;
      if (e.key.startsWith('@') || value is! String) continue;
      if (allowed.contains(e.key)) continue;
      if (banned.hasMatch(value)) offenders.add('${e.key}: $value');
    }
    expect(offenders, isEmpty);
  });

  test('the guard words really match (the check is not vacuous)', () {
    for (final s in [
      'bad food',
      'You cheated',
      'Feel guilty',
      'Failed',
      'Over budget',
      'exceeded',
      'too much',
      '5 day streak',
      'Earn a reward',
      'New badge',
    ]) {
      expect(banned.hasMatch(s), isTrue, reason: s);
    }
    expect(banned.hasMatch('Estimates only'), isFalse);
  });

  test('the alarm-colour guard really matches (QA)', () {
    final alarm = RegExp(
      r'Colors\.red|colorScheme\.error|Colors\.redAccent|errorContainer',
    );
    for (final s in [
      'color: Colors.red',
      'theme.colorScheme.error',
      'Colors.redAccent',
      'errorContainer',
    ]) {
      expect(alarm.hasMatch(s), isTrue, reason: s);
    }
    expect(alarm.hasMatch('colorScheme.primary'), isFalse);
  });

  test('food screens use no error or red colours', () {
    final files = [
      for (final feature in [
        'estimate',
        'meal_log',
        'summary',
        'onboarding',
        'history',
        'food_search',
      ])
        ...() {
          final dir = Directory('lib/features/$feature/presentation');
          return dir.existsSync()
              ? dir
                    .listSync(recursive: true)
                    .whereType<File>()
                    .where((f) => f.path.endsWith('.dart'))
              : <File>[];
        }(),
    ];
    expect(files, isNotEmpty);
    final alarm = RegExp(
      r'Colors\.red|colorScheme\.error|Colors\.redAccent|errorContainer',
    );
    final offenders = [
      for (final f in files)
        if (alarm.hasMatch(f.readAsStringSync())) f.path,
    ];
    expect(offenders, isEmpty);
  });

  test('ranges are formatted only in range_format.dart', () {
    final offenders = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.replaceAll(r'\', '/').startsWith('lib/l10n/') &&
            !f.path.replaceAll(r'\', '/').endsWith('/range_format.dart') &&
            RegExp(
              r'\.(kcalRange|gramsRange)\(',
            ).hasMatch(f.readAsStringSync()))
          f.path,
    ];
    expect(offenders, isEmpty);
  });

  // Hide-numbers mode (SNC-10): one formatter decides, so no screen may build
  // a calorie or macro figure another way.
  List<File> dartFiles(String dir) => [
    for (final f in Directory(dir).listSync(recursive: true))
      if (f is File &&
          f.path.endsWith('.dart') &&
          !f.path.replaceAll(r'\', '/').contains('/l10n/'))
        f,
  ];

  test('every RangeFormatter is built with the hide-numbers setting', () {
    final offenders = <String>[];
    for (final f in dartFiles('lib')) {
      final path = f.path.replaceAll(r'\', '/');
      if (path.endsWith('/range_format.dart')) continue;
      final text = f.readAsStringSync();
      for (final m in RegExp(r'RangeFormatter\(([^;]*?)\);').allMatches(text)) {
        if (!m.group(1)!.contains('hidden:')) offenders.add(path);
      }
    }
    expect(offenders, isEmpty);
  });

  test('screens do not format numbers themselves', () {
    final offenders = [
      for (final f in dartFiles('lib/features'))
        if (f.path.replaceAll(r'\', '/').contains('/presentation/') &&
            !f.path.replaceAll(r'\', '/').endsWith('/range_format.dart') &&
            RegExp(r'NumberFormat').hasMatch(f.readAsStringSync()))
          f.path,
    ];
    expect(offenders, isEmpty);
  });

  test('summary strings never say left, remaining or over', () {
    final arb =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    final words = RegExp(r'\b(left|remaining|over|under|saved you)\b');
    final offenders = [
      for (final e in arb.entries)
        if (e.key.startsWith('summary') &&
            e.value is String &&
            words.hasMatch(e.value as String))
          e.key,
    ];
    expect(offenders, isEmpty);
    expect(arb.keys.where((k) => k.startsWith('summary')), isNotEmpty);
  });

  test('the summary card has no progress bar or alarm colour', () {
    final text = File(
      'lib/features/summary/presentation/today_card.dart',
    ).readAsStringSync();
    expect(text, isNot(contains('ProgressIndicator')));
    expect(text, isNot(contains('errorContainer')));
    expect(text, isNot(contains('Colors.')));
  });

  test('target and onboarding strings never praise or push a target', () {
    final arb =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    final praise = RegExp(
      r'\b(great|good|nice|well done|congrat\w*|amazing|proud|lose|burn|goal weight)\b',
      caseSensitive: false,
    );
    final keys = arb.keys.where(
      (k) =>
          k.startsWith('target') ||
          k.startsWith('onboarding') ||
          k.startsWith('blocked') ||
          k.startsWith('settingsTarget'),
    );
    expect(keys, isNotEmpty);
    final offenders = [
      for (final k in keys)
        if (arb[k] is String && praise.hasMatch(arb[k] as String)) k,
    ];
    expect(offenders, isEmpty);
  });

  test('history: no alarm colour, no target line, no streak or verdict', () {
    final files = dartFiles('lib/features/history');
    expect(files, isNotEmpty);
    final alarm = RegExp(
      r'Colors\.|colorScheme\.error|errorContainer|streak|target',
      caseSensitive: false,
    );
    final offenders = [
      for (final f in files)
        if (alarm.hasMatch(
          f
              .readAsLinesSync()
              .where((l) => !l.trimLeft().startsWith('//'))
              .join('\n'),
        ))
          f.path,
    ];
    expect(offenders, isEmpty);
  });

  test('history shows numbers only as ranges with the estimate label', () {
    final screen = File(
      'lib/features/history/presentation/history_screen.dart',
    ).readAsStringSync();
    final day = File(
      'lib/features/history/presentation/history_day_screen.dart',
    ).readAsStringSync();
    for (final text in [screen, day]) {
      expect(text, contains('RangeFormatter('));
      expect(text, contains('hideNumbersProvider'));
      expect(text, contains('estimateLabel'));
    }
  });

  test('manual entry: no alarm colour, and no red error decoration', () {
    final text = File(
      'lib/features/meal_log/presentation/manual_entry_screen.dart',
    ).readAsStringSync();
    // `errorText` paints the field and message in the theme's error red.
    expect(
      RegExp(
        r'Colors\.|colorScheme\.error|errorContainer|errorText:',
      ).hasMatch(text),
      isFalse,
    );
  });

  test('history strings use no praise, shame or streak words', () {
    final arb =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    final words = RegExp(
      r'\b(good|bad|great|best|worst|goal|on track|streak)\b',
      caseSensitive: false,
    );
    final keys = arb.keys.where((k) => k.startsWith('history'));
    expect(keys, isNotEmpty);
    expect([
      for (final k in keys)
        if (arb[k] is String && words.hasMatch(arb[k] as String)) k,
    ], isEmpty);
  });

  test('no language promises unlimited scans', () {
    final claim = RegExp(
      r'unlimited|no daily limit|không giới hạn|tanpa batas|ilimitad|'
      r'sin límite|sem limite',
      caseSensitive: false,
    );
    expect(claim.hasMatch('Unlimited scans'), isTrue);
    for (final locale in ['en', 'vi', 'id', 'es', 'pt']) {
      final arb =
          jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
              as Map<String, dynamic>;
      final offenders = [
        for (final e in arb.entries)
          if (!e.key.startsWith('@') &&
              e.value is String &&
              claim.hasMatch(e.value as String))
            '${e.key}: ${e.value}',
      ];
      expect(offenders, isEmpty, reason: locale);
    }
    // Store listings and in-app legal text too.
    final docs = [
      for (final dir in ['docs/store/listing', 'assets/legal'])
        ...Directory(dir).listSync().whereType<File>(),
    ];
    expect(docs, isNotEmpty);
    expect([
      for (final f in docs)
        if (claim.hasMatch(f.readAsStringSync())) f.path,
    ], isEmpty);
  });
}
