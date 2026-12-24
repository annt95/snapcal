import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/pro/presentation/privacy_screen.dart';
import 'package:snapcal/l10n/app_localizations.dart';

void main() {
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
