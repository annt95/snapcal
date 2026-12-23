import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';

void main() {
  test('a number too long to be finite is refused', () {
    final huge = '9' * 400;
    for (final line in [
      'u1\tA\t\t\t\t\t$huge\t1\t1\t1\t',
      'u1\tA\t\t\t\t\t1-$huge\t1\t1\t1\t',
      'u1\tA\t\t\t\t\t1\t1\t1\t1\tcup:$huge',
    ]) {
      expect(() => parseFoodRow(line), throwsFormatException);
    }
  });
}
