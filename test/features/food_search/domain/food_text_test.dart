import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/food_search/domain/food_text.dart';

void main() {
  test('case and diacritics are folded, also in decomposed input', () {
    for (final text in ['Phở', 'PHO', 'PHỞ', 'pho\u031b\u0309']) {
      expect(foldText(text), 'pho', reason: text);
    }
    expect(foldText('Đậu'), 'dau');
    expect(foldText('ção'), 'cao');
    expect(foldText('bún chả nướng'), 'bun cha nuong');
  });

  test('decomposed Vietnamese vowels are composed, in any mark order', () {
    expect(composeVietnamese('e\u0323\u0302'), 'ệ');
    expect(composeVietnamese('e\u0302\u0323'), 'ệ');
    expect(composeVietnamese('\u00ea\u0301'), 'ế');
    expect(composeVietnamese('u\u031b\u0303a'), 'ữa');
    expect(composeVietnamese('n\u0303 phở'), 'n\u0303 phở');
  });

  test('words split on anything that is not a letter or digit', () {
    expect(splitWords('soup, pho (with meat) 2%-fat'), [
      'soup',
      'pho',
      'with',
      'meat',
      '2',
      'fat',
    ]);
    expect(splitWords('  '), isEmpty);
  });
}
