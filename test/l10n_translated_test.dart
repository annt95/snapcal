import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const locales = ['vi', 'id', 'es', 'pt'];
  final placeholderPattern = RegExp(r'\{([a-zA-Z0-9_]+)\}');

  // Keys that may equal the English value in every language: brand names and
  // values made only of a number or unit, with no words to translate.
  const allowedEverywhere = {
    'appTitle',
    'paywallTitle',
    'gramsZero',
    'kcalRange',
    'gramsRange',
    'foodUnitGrams',
  };

  // Words that are genuinely spelled the same in that language.
  const allowedPerLocale = {
    'id': {'estimateProtein'},
    'es': {'onboardingNo', 'settingsPlanDetail'},
  };

  Map<String, String> loadMessages(String locale) {
    final file = File('lib/l10n/app_$locale.arb');
    expect(file.existsSync(), isTrue, reason: 'Missing ${file.path}');
    final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    return {
      for (final entry in raw.entries)
        if (!entry.key.startsWith('@')) entry.key: entry.value as String,
    };
  }

  group('ARB values are translated, not copied from en', () {
    late Map<String, String> en;

    setUpAll(() {
      en = loadMessages('en');
    });

    for (final locale in locales) {
      test('$locale has no untranslated values and matching placeholders', () {
        final target = loadMessages(locale);
        final allowed = {...allowedEverywhere, ...?allowedPerLocale[locale]};
        final untranslated = [
          for (final entry in en.entries)
            if (target[entry.key] == entry.value &&
                !allowed.contains(entry.key))
              entry.key,
        ];
        expect(
          untranslated,
          isEmpty,
          reason: '$locale values still equal the English text',
        );
        for (final entry in en.entries) {
          Set<String> vars(String s) =>
              placeholderPattern.allMatches(s).map((m) => m.group(1)!).toSet();
          expect(
            vars(target[entry.key] ?? ''),
            equals(vars(entry.value)),
            reason: 'Placeholder mismatch for ${entry.key} in $locale',
          );
        }
      });
    }
  });
}
