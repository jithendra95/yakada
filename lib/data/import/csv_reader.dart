/// One CSV record and the line where it starts, counted from 1.
typedef CsvRecord = ({int line, List<String> cells});

/// Reads CSV text with commas, semicolons, or tabs. The header decides.
///
/// Quoted cells can hold separators, line breaks, and doubled quotes. Blank
/// lines are left out. Throws [FormatException] if a quote never closes.
List<CsvRecord> readCsv(String text) {
  const quote = 0x22, cr = 0x0D, lf = 0x0A;
  var i = text.startsWith('\u{FEFF}') ? 1 : 0;
  final separator = _separatorOf(text);
  final records = <CsvRecord>[];
  var cells = <String>[];
  var line = 1;
  var recordLine = 1;

  void endRecord() {
    if (cells.any((c) => c.trim().isNotEmpty)) {
      records.add((line: recordLine, cells: cells));
    }
    cells = [];
  }

  while (i < text.length) {
    if (cells.isEmpty) recordLine = line;
    // One cell per pass.
    final cell = StringBuffer();
    if (text.codeUnitAt(i) == quote) {
      final openedAt = line;
      i++;
      while (true) {
        final end = text.indexOf('"', i);
        if (end < 0) {
          throw FormatException('The quote in line $openedAt never closes.');
        }
        final part = text.substring(i, end);
        line += _lineBreaks(part);
        cell.write(part);
        i = end + 1;
        if (i >= text.length || text.codeUnitAt(i) != quote) break;
        cell.write('"');
        i++;
      }
    }
    final start = i;
    while (i < text.length) {
      final c = text.codeUnitAt(i);
      if (c == separator || c == cr || c == lf) break;
      i++;
    }
    cell.write(text.substring(start, i));
    cells.add(cell.toString());

    if (i >= text.length) break;
    final end = text.codeUnitAt(i++);
    if (end == separator) {
      // A separator at the end of the file starts one more empty cell.
      if (i == text.length) cells.add('');
      continue;
    }
    if (end == cr && i < text.length && text.codeUnitAt(i) == lf) i++;
    line++;
    endRecord();
  }
  endRecord();
  return records;
}

int _lineBreaks(String text) => _lineBreak.allMatches(text).length;
final _lineBreak = RegExp('\r\n|\r|\n');

int _separatorOf(String text) {
  final header = _firstLine.firstMatch(text)?[0] ?? '';
  var best = ',';
  for (final candidate in const [';', '\t']) {
    if (candidate.allMatches(header).length > best.allMatches(header).length) {
      best = candidate;
    }
  }
  return best.codeUnitAt(0);
}

/// The first line with content.
final _firstLine = RegExp('[^\r\n\u{FEFF}][^\r\n]*');
