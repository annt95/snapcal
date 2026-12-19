import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/bytes_format.dart';

const _nbsp = ' ';

void main() {
  group('formatBytes', () {
    // Decimal separator is "." in en and "," elsewhere.
    const table = <String, List<String>>{
      'en': [
        '999${_nbsp}B',
        '312${_nbsp}KB',
        '999${_nbsp}KB',
        '1.0${_nbsp}MB',
        '1.2${_nbsp}MB',
        '4.2${_nbsp}MB',
      ],
      'vi': [
        '999${_nbsp}B',
        '312${_nbsp}KB',
        '999${_nbsp}KB',
        '1,0${_nbsp}MB',
        '1,2${_nbsp}MB',
        '4,2${_nbsp}MB',
      ],
      'id': [
        '999${_nbsp}B',
        '312${_nbsp}KB',
        '999${_nbsp}KB',
        '1,0${_nbsp}MB',
        '1,2${_nbsp}MB',
        '4,2${_nbsp}MB',
      ],
      'es': [
        '999${_nbsp}B',
        '312${_nbsp}KB',
        '999${_nbsp}KB',
        '1,0${_nbsp}MB',
        '1,2${_nbsp}MB',
        '4,2${_nbsp}MB',
      ],
      'pt': [
        '999${_nbsp}B',
        '312${_nbsp}KB',
        '999${_nbsp}KB',
        '1,0${_nbsp}MB',
        '1,2${_nbsp}MB',
        '4,2${_nbsp}MB',
      ],
    };
    const inputs = [999, 312000, 999499, 999500, 1200000, 4200000];

    table.forEach((locale, expected) {
      test(locale, () {
        expect([for (final b in inputs) formatBytes(b, locale)], expected);
      });
    });
  });

  group('QA: formatBytes boundaries (1 KB = 1000 B, never 1024)', () {
    const nb = ' ';
    const cases = <int, String>{
      0: '0${nb}B',
      1: '1${nb}B',
      999: '999${nb}B',
      1000: '1${nb}KB', // 1000 B is 1 KB, not "0.98 KB" or "1000 B"
      1023: '1${nb}KB',
      1024: '1${nb}KB',
      1499: '1${nb}KB',
      1500: '2${nb}KB', // rounds half up
      200000: '200${nb}KB', // the 200 KB preset shows as exactly 200 KB
      999499: '999${nb}KB',
      999500: '1.0${nb}MB', // never "1000 KB"
      999999: '1.0${nb}MB',
      1000000: '1.0${nb}MB',
      1049999: '1.0${nb}MB',
      1050000: '1.1${nb}MB',
      2000000: '2.0${nb}MB',
      24000000: '24.0${nb}MB',
    };
    cases.forEach((bytes, expected) {
      test(
        '$bytes -> $expected',
        () => expect(formatBytes(bytes, 'en'), expected),
      );
    });

    test(
      'thousands grouping in a locale that uses it is applied below 1 MB only through the number format',
      () {
        expect(formatBytes(123456, 'vi'), '123${nb}KB');
        expect(formatBytes(1234567, 'pt'), '1,2${nb}MB');
      },
    );

    test(
      'the unit is separated by a non-breaking space so a size never wraps between number and unit',
      () {
        for (final b in [5, 5000, 5000000]) {
          expect(formatBytes(b, 'en'), contains(nb));
          expect(formatBytes(b, 'en'), isNot(contains(' ')));
        }
      },
    );
  });

  group('QA: percentChange', () {
    test('growth, shrink to nothing, and rounding at the half', () {
      expect(percentChange(1000, 0), -100);
      expect(percentChange(1000, 2000), 100);
      expect(percentChange(3, 2), -33);
      expect(percentChange(1000, 999), 0); // -0.1 %
      expect(percentChange(1000, 995), -1); // -0.5 % rounds away from zero
      expect(percentChange(1000, 1005), 1);
    });

    test(
      'formatPercentChange never prints a sign for 0 and prints one for +/-',
      () {
        expect(formatPercentChange(1000, 999, 'en'), '0');
        expect(formatPercentChange(1000, 0, 'en'), '−100');
        expect(formatPercentChange(1000, 2000, 'en'), '+100');
        expect(formatPercentChange(0, 500, 'en'), '0');
      },
    );
  });

  test('percentChange: 4.2 MB -> 312 KB is -93', () {
    expect(percentChange(4200000, 312000), -93);
    expect(percentChange(1000, 1000), 0);
    expect(percentChange(1000, 1120), 12);
    expect(percentChange(0, 100), 0);
  });

  test('formatPercentChange uses U+2212 for a decrease', () {
    expect(formatPercentChange(4200000, 312000, 'en'), '−93');
    expect(formatPercentChange(1000, 1120, 'en'), '+12');
    expect(formatPercentChange(1000, 1000, 'en'), '0');
  });
}
