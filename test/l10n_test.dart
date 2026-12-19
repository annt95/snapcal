import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _locales = ['en', 'vi', 'id', 'es', 'pt'];

Map<String, String> _load(String locale) {
  final raw =
      jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
          as Map<String, dynamic>;
  return {
    for (final e in raw.entries)
      if (!e.key.startsWith('@')) e.key: e.value as String,
  };
}

Set<String> _placeholders(String value) =>
    RegExp(r'\{(\w+)\}').allMatches(value).map((m) => m.group(1)!).toSet();

void main() {
  final en = _load('en');

  for (final locale in _locales.skip(1)) {
    group(locale, () {
      final other = _load(locale);

      test('has exactly the English key set', () {
        expect(
          other.keys.toSet().difference(en.keys.toSet()),
          isEmpty,
          reason: 'extra keys',
        );
        expect(
          en.keys.toSet().difference(other.keys.toSet()),
          isEmpty,
          reason: 'missing keys',
        );
      });

      test('uses the same placeholders as English for every key', () {
        for (final key in en.keys) {
          expect(
            _placeholders(other[key]!),
            _placeholders(en[key]!),
            reason: key,
          );
        }
      });

      test('has no empty values', () {
        for (final e in other.entries) {
          expect(e.value.trim(), isNotEmpty, reason: e.key);
        }
      });
    });
  }

  test('English has no empty values', () {
    for (final e in en.entries) {
      expect(e.value.trim(), isNotEmpty, reason: e.key);
    }
  });
}
