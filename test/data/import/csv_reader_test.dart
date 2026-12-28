import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/import/csv_reader.dart';

void main() {
  List<List<String>> cells(String text) => [
    for (final r in readCsv(text)) r.cells,
  ];

  test('reads quotes, separators, and line breaks inside cells', () {
    expect(cells('a,b\n"x, ""y""","1\n2"\n'), [
      ['a', 'b'],
      ['x, "y"', '1\n2'],
    ]);
  });

  test('the header decides the separator', () {
    expect(cells('a;b\n1,5;2'), [
      ['a', 'b'],
      ['1,5', '2'],
    ]);
    expect(cells('a\tb\n1,5\t2'), [
      ['a', 'b'],
      ['1,5', '2'],
    ]);
  });

  test('ignores a byte order mark, CRLF, and blank rows', () {
    expect(cells('\u{FEFF}"a",b\r\n\r\n,\r\n1,\r\n'), [
      ['a', 'b'],
      ['1', ''],
    ]);
  });

  test('keeps an empty last cell at the end of the file', () {
    expect(cells('a,b\n1,').last, ['1', '']);
    expect(cells('a,b\n1,""').last, ['1', '']);
  });

  test('counts lines through quoted breaks and blank rows', () {
    final lines = readCsv('a,b\n"1\r\n2",x\n\n3,y').map((r) => r.line);
    expect(lines, [1, 2, 5]);
  });

  test('an open quote is an error, not one huge cell', () {
    expect(() => readCsv('a,b\n1,"x\n2,y\n'), throwsFormatException);
  });

  test('empty text has no records', () => expect(readCsv(''), isEmpty));
}
