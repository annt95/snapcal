/// A small RFC 4180 reader: quoted fields, doubled quotes, commas and line
/// breaks inside quotes, LF or CRLF. Enough for the FoodData Central files
/// without adding a package.
library;

List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;

  void endField() {
    row.add(field.toString());
    field.clear();
  }

  void endRow() {
    endField();
    rows.add(row);
    row = <String>[];
  }

  // A byte order mark would become part of the first column name.
  var i = text.startsWith('\uFEFF') ? 1 : 0;
  for (; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        field.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      endField();
    } else if (c == '\n') {
      endRow();
    } else if (c != '\r') {
      field.write(c);
    }
  }
  if (quoted) throw const FormatException('unclosed quote');
  if (field.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}
