import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/pro/presentation/privacy_screen.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The file with its checkout's line ends taken out.
String _policy() => File(
  'assets/legal/privacy_policy.md',
).readAsStringSync().replaceAll('\r\n', '\n');

/// What each line has to say once its leading marker is gone. Unlike a
/// comparison that drops every `-` and space, this sees a changed word.
List<String> _expected(String policy) => [
  for (final line in policy.split('\n').map((l) => l.trim()))
    if (line.isNotEmpty)
      line.replaceFirst(RegExp(r'^(#+ |- )'), '').replaceAll('**', ''),
];

Future<void> _pump(WidgetTester tester, String policy) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [privacyPolicyProvider.overrideWith((ref) => policy)],
      child: MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const PrivacyScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> _shown(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(Text),
      ),
    )
    .map((t) => t.data!)
    .toList();

void main() {
  for (final (ends, eol) in [('LF', '\n'), ('CRLF', '\r\n')]) {
    testWidgets('every line shows unchanged with $ends line ends, narrow, '
        'large text, dark', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(tester, _policy().replaceAll('\n', eol));
      expect(_shown(tester), _expected(_policy()));
      await tester.scrollUntilVisible(
        find.textContaining('For privacy questions'),
        600,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('screen readers get the headings as headers', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _policy());
    final headings = [
      for (final line in _policy().split('\n'))
        if (line.startsWith('#')) line.replaceFirst(RegExp('^#+ '), ''),
    ];
    expect(headings, isNotEmpty);
    for (final heading in headings) {
      expect(
        tester.getSemantics(find.text(heading, skipOffstage: false).last),
        isSemantics(isHeader: true, label: heading),
        reason: heading,
      );
    }
    semantics.dispose();
  });

  testWidgets('the real policy shows in full, without Markdown marks', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final policy = File('assets/legal/privacy_policy.md').readAsStringSync();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [privacyPolicyProvider.overrideWith((ref) => policy)],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PrivacyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final shown = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data!)
        .toList();
    expect(shown.where((t) => RegExp(r'^#|^- |\*\*').hasMatch(t)), isEmpty);
    // Nothing of a legal text may get lost on the way.
    String plain(String s) => s.replaceAll(RegExp(r'[\s#*-]'), '');
    expect(plain(shown.join()), plain(policy));
    expect(tester.takeException(), isNull);
  });
}
