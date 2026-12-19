import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const locales = ['vi', 'id', 'es', 'pt'];
  final placeholderPattern = RegExp(r'\{([a-zA-Z0-9_]+)\}');

  Map<String, String> loadMessages(String locale) {
    final file = File('lib/l10n/app_$locale.arb');
    expect(file.existsSync(), isTrue, reason: 'Missing ${file.path}');
    final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final messages = <String, String>{};
    for (final entry in raw.entries) {
      if (entry.key.startsWith('@')) continue;
      expect(
        entry.value,
        isA<String>(),
        reason: 'Key ${entry.key} in $locale must be a String',
      );
      messages[entry.key] = entry.value as String;
    }
    return messages;
  }

  group('ARB localization parity across en, vi, id, es, pt', () {
    late Map<String, String> en;

    setUpAll(() {
      en = loadMessages('en');
    });

    for (final locale in locales) {
      test(
        '$locale has exact key set, non-empty values, and matching placeholders',
        () {
          final target = loadMessages(locale);
          expect(
            target.keys.toSet(),
            equals(en.keys.toSet()),
            reason: 'Key mismatch between en and $locale',
          );
          for (final entry in en.entries) {
            final value = target[entry.key]!;
            expect(
              value.trim(),
              isNotEmpty,
              reason: 'Empty translation for ${entry.key} in $locale',
            );
            final enVars = placeholderPattern
                .allMatches(entry.value)
                .map((m) => m.group(1)!)
                .toSet();
            final targetVars = placeholderPattern
                .allMatches(value)
                .map((m) => m.group(1)!)
                .toSet();
            expect(
              targetVars,
              equals(enVars),
              reason: 'Placeholder mismatch for ${entry.key} in $locale',
            );
          }
        },
      );
    }
  });
}
