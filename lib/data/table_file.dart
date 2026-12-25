import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml_events.dart';

/// A sheet as rows of text, whatever kind of file it came in.
typedef Rows = List<List<String>>;

/// A file that is not a table, or one of a kind that can't be read here.
class NotATable implements Exception {
  const NotATable({this.oldExcel = false, this.backup = false});

  /// Excel from before 2007. Saving it again in Excel or Sheets makes it new.
  final bool oldExcel;

  /// A database, which is what the backup of most apps is.
  final bool backup;
}

/// The biggest file, packed or unpacked. Ten years of spending is far below.
const _mostBytes = 60 * 1024 * 1024;

bool _starts(Uint8List bytes, List<int> mark) {
  if (bytes.length < mark.length) return false;
  for (var i = 0; i < mark.length; i++) {
    if (bytes[i] != mark[i]) return false;
  }
  return true;
}

/// Reads every sheet in [bytes]: CSV, Excel, a web page that calls itself
/// Excel, or a zip of those. What the file is decides, not its name.
List<Rows> readTables(Uint8List bytes, {bool inZip = false}) {
  if (bytes.length > _mostBytes) throw const NotATable();
  if (_starts(bytes, const [0xD0, 0xCF, 0x11, 0xE0])) {
    throw const NotATable(oldExcel: true);
  }
  if (_starts(bytes, ascii.encode('SQLite format 3'))) {
    throw const NotATable(backup: true);
  }
  if (_starts(bytes, const [0x50, 0x4B, 3, 4])) {
    final Archive zip;
    try {
      zip = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const NotATable();
    }
    if (zip.files.fold(0, (sum, f) => sum + f.size) > _mostBytes) {
      throw const NotATable();
    }
    if (zip.find('xl/workbook.xml') != null) return _excel(zip);
    if (inZip) throw const NotATable();
    final all = <Rows>[
      for (final file in zip.files)
        if (file.isFile && RegExp(r'\.(csv|xlsx?)$').hasMatch(file.name))
          ...readTables(_unpacked(file), inZip: true),
    ];
    if (all.isEmpty) throw const NotATable();
    return all;
  }
  final text = _text(bytes);
  if (text.contains('\u0000')) throw const NotATable();
  if (RegExp(r'<table[\s>]', caseSensitive: false).hasMatch(text)) {
    return [_webTable(text)];
  }
  return [_csv(text)];
}

/// Stops when there is more in it than the zip says.
Uint8List _unpacked(ArchiveFile file) {
  try {
    return file.readBytes()!;
  } catch (_) {
    throw const NotATable();
  }
}

String _text(Uint8List bytes) {
  final little = _starts(bytes, const [0xFF, 0xFE]);
  if (little || _starts(bytes, const [0xFE, 0xFF])) {
    final view = ByteData.sublistView(bytes);
    return String.fromCharCodes([
      for (var i = 2; i + 1 < bytes.length; i += 2)
        view.getUint16(i, little ? Endian.little : Endian.big),
    ]);
  }
  final from = _starts(bytes, const [0xEF, 0xBB, 0xBF]) ? 3 : 0;
  final body = Uint8List.sublistView(bytes, from);
  try {
    return utf8.decode(body);
  } on FormatException {
    return latin1.decode(body);
  }
}

/// Quotes may hold separators, line breaks and doubled quotes.
Rows _csv(String text) {
  final firstLine = text.split(RegExp(r'[\r\n]')).first;
  var separator = ',';
  for (final other in [';', '\t']) {
    if (other.allMatches(firstLine).length >
        separator.allMatches(firstLine).length) {
      separator = other;
    }
  }
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  void endCell() {
    row.add(cell.toString().trim());
    cell.clear();
  }

  void endRow() {
    endCell();
    if (row.any((c) => c.isNotEmpty)) rows.add(row);
    row = [];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write(c);
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"' && cell.toString().trim().isEmpty) {
      cell.clear();
      quoted = true;
    } else if (c == separator) {
      endCell();
    } else if (c == '\n' || c == '\r') {
      endRow();
    } else {
      cell.write(c);
    }
  }
  endRow();
  return rows;
}

Rows _webTable(String text) {
  String plain(String html) => html
      .replaceAll(RegExp(r'<[^<>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final cell = RegExp(
    r'<t[dh](?:\s[^<>]*)?>(.*?)(?=</t[dh]>|<t[dh][\s>]|$)',
    caseSensitive: false,
    dotAll: true,
  );
  return [
    for (final row in text.split(RegExp(r'<tr[\s>]', caseSensitive: false)))
      if ([for (final m in cell.allMatches(row)) plain(m[1]!)] case final cells
          when cells.any((c) => c.isNotEmpty))
        cells,
  ];
}

/// The sheets of an Excel file. A date is a number there, and stays one.
List<Rows> _excel(Archive zip) {
  try {
    Iterable<XmlEvent> read(ArchiveFile file) =>
        parseEvents(utf8.decode(file.readBytes()!));
    final shared = <String>[];
    if (zip.find('xl/sharedStrings.xml') case final file?) {
      final said = StringBuffer();
      var inText = false, sounds = false;
      for (final e in read(file)) {
        switch (e) {
          case XmlStartElementEvent(localName: 'si'):
            said.clear();
            if (e.isSelfClosing) shared.add('');
          case XmlEndElementEvent(localName: 'si'):
            shared.add(said.toString());
          // How a Japanese word sounds is not part of it.
          case XmlStartElementEvent(localName: 'rPh'):
            sounds = !e.isSelfClosing;
          case XmlEndElementEvent(localName: 'rPh'):
            sounds = false;
          case XmlStartElementEvent(localName: 't'):
            inText = !e.isSelfClosing;
          case XmlEndElementEvent(localName: 't'):
            inText = false;
          case XmlTextEvent() when inText && !sounds:
            said.write(e.value);
          case XmlCDATAEvent() when inText && !sounds:
            said.write(e.value);
          default:
        }
      }
    }
    return [
      for (final file in zip.files)
        if (RegExp(r'^xl/worksheets/[^/]+\.xml$').hasMatch(file.name))
          _sheet(read(file), shared),
    ];
  } catch (_) {
    throw const NotATable();
  }
}

Rows _sheet(Iterable<XmlEvent> events, List<String> shared) {
  final rows = <List<String>>[];
  var row = <String>[];
  var column = -1, inValue = false;
  String? type;
  final said = StringBuffer();
  void put() {
    while (row.length <= column) {
      row.add('');
    }
    final text = said.toString();
    row[column] = type == 's' ? shared[int.parse(text)] : text.trim();
  }

  for (final e in events) {
    switch (e) {
      case XmlStartElementEvent(localName: 'row'):
        row = [];
        column = -1;
      case XmlEndElementEvent(localName: 'row'):
        if (row.any((c) => c.isNotEmpty)) rows.add(row);
      case XmlStartElementEvent(localName: 'c'):
        String? of(String name) =>
            e.attributes.where((a) => a.name == name).firstOrNull?.value;
        type = of('t');
        column = switch (of('r')) {
          null => column + 1,
          final place => _column(place),
        };
        if (column > 200) throw const NotATable();
        said.clear();
      case XmlEndElementEvent(localName: 'c'):
        if (said.isNotEmpty) put();
      case XmlStartElementEvent(localName: 'v' || 't'):
        inValue = !e.isSelfClosing;
      case XmlEndElementEvent(localName: 'v' || 't'):
        inValue = false;
      case XmlTextEvent() when inValue:
        said.write(e.value);
      case XmlCDATAEvent() when inValue:
        said.write(e.value);
      default:
    }
  }
  return rows;
}

/// "C7" is column 2.
int _column(String place) {
  var n = 0;
  for (final c in place.codeUnits) {
    if (c < 65 || c > 90) break;
    n = n * 26 + c - 64;
  }
  return n - 1;
}
