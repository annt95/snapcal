/// Text folding for search: the index and the query both go through here, so
/// "Phở", "PHO" and a decomposed "phở" all become "pho".
library;

// Precomposed letters by base letter, as inclusive code point ranges. Written
// as ranges because the Vietnamese block alone holds 90 letters.
const List<(String, int, int)> _ranges = [
  // Latin-1.
  ('a', 0xC0, 0xC5), ('c', 0xC7, 0xC7), ('e', 0xC8, 0xCB),
  ('i', 0xCC, 0xCF), ('d', 0xD0, 0xD0), ('n', 0xD1, 0xD1),
  ('o', 0xD2, 0xD6), ('o', 0xD8, 0xD8), ('u', 0xD9, 0xDC),
  ('y', 0xDD, 0xDD), ('a', 0xE0, 0xE5), ('c', 0xE7, 0xE7),
  ('e', 0xE8, 0xEB), ('i', 0xEC, 0xEF), ('d', 0xF0, 0xF0),
  ('n', 0xF1, 0xF1), ('o', 0xF2, 0xF6), ('o', 0xF8, 0xF8),
  ('u', 0xF9, 0xFC), ('y', 0xFD, 0xFD), ('y', 0xFF, 0xFF),
  // Latin Extended-A.
  ('a', 0x100, 0x105), ('c', 0x106, 0x10D), ('d', 0x10E, 0x111),
  ('e', 0x112, 0x11B), ('g', 0x11C, 0x123), ('h', 0x124, 0x127),
  ('i', 0x128, 0x131), ('j', 0x134, 0x135), ('k', 0x136, 0x138),
  ('l', 0x139, 0x142), ('n', 0x143, 0x14B), ('o', 0x14C, 0x151),
  ('r', 0x154, 0x159), ('s', 0x15A, 0x161), ('t', 0x162, 0x167),
  ('u', 0x168, 0x173), ('w', 0x174, 0x175), ('y', 0x176, 0x178),
  ('z', 0x179, 0x17E), ('s', 0x17F, 0x17F),
  // Vietnamese o and u with horn sit in Latin Extended-B.
  ('o', 0x1A0, 0x1A1), ('u', 0x1AF, 0x1B0),
  // Vietnamese.
  ('a', 0x1EA0, 0x1EB7), ('e', 0x1EB8, 0x1EC7), ('i', 0x1EC8, 0x1ECB),
  ('o', 0x1ECC, 0x1EE3), ('u', 0x1EE4, 0x1EF1), ('y', 0x1EF2, 0x1EF9),
];

final Map<int, String> _base = {
  for (final (letter, from, to) in _ranges)
    for (var c = from; c <= to; c++) c: letter,
};

// Combining marks left over in decomposed (NFD) input.
final _marks = RegExp(r'[\u0300-\u036F]');
final _gap = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

const _tones = '\u0300\u0301\u0303\u0309\u0323';
const _shaped = {
  'a\u0302': 'â',
  'a\u0306': 'ă',
  'e\u0302': 'ê',
  'o\u0302': 'ô',
  'o\u031B': 'ơ',
  'u\u031B': 'ư',
};
// Each vowel with the tones of [_tones], in that order.
const _toned = {
  'a': 'àáãảạ',
  'ă': 'ằắẵẳặ',
  'â': 'ầấẫẩậ',
  'e': 'èéẽẻẹ',
  'ê': 'ềếễểệ',
  'i': 'ìíĩỉị',
  'o': 'òóõỏọ',
  'ô': 'ồốỗổộ',
  'ơ': 'ờớỡởợ',
  'u': 'ùúũủụ',
  'ư': 'ừứữửự',
  'y': 'ỳýỹỷỵ',
};
final _decomposed = RegExp(r'([aăâeêioôơuưy])([\u0300-\u036F]+)');

/// Puts decomposed Vietnamese vowels back together, in whatever order the marks
/// came. Ranking compares typed diacritics with the names, which are composed.
String composeVietnamese(String lower) =>
    lower.replaceAllMapped(_decomposed, (m) {
      var letter = m[1]!;
      var tone = -1;
      final rest = StringBuffer();
      for (final mark in m[2]!.split('')) {
        final shaped = _shaped['$letter$mark'];
        if (shaped != null) {
          letter = shaped;
        } else if (tone < 0 && _tones.contains(mark)) {
          tone = _tones.indexOf(mark);
        } else {
          rest.write(mark);
        }
      }
      return '${tone < 0 ? letter : _toned[letter]![tone]}$rest';
    });

/// Lower case without diacritics.
String foldText(String text) {
  final out = StringBuffer();
  for (final rune in text.toLowerCase().replaceAll(_marks, '').runes) {
    out.write(_base[rune] ?? String.fromCharCode(rune));
  }
  return out.toString();
}

/// The words of [text], split on anything that is not a letter or digit.
List<String> splitWords(String text) =>
    text.split(_gap).where((w) => w.isNotEmpty).toList();
