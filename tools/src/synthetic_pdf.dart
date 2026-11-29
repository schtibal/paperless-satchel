import 'dart:convert';
import 'dart:typed_data';

const _catalog = 1;
const _pageTree = 2;
const _font = 3;
const _info = 4;
const _firstPage = 5;

/// Builds a small A4 PDF with one text line per entry in each of [pages].
///
/// Only text that Latin-1 can hold, because the fonts are built in.
Uint8List buildPdf({required String title, required List<List<String>> pages}) {
  final pageIds = [for (var i = 0; i < pages.length; i++) _firstPage + 2 * i];
  final kids = pageIds.map((id) => '$id 0 R').join(' ');
  final objects = [
    '<< /Type /Catalog /Pages $_pageTree 0 R >>',
    '<< /Type /Pages /Kids [$kids] /Count ${pages.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding >>',
    '<< /Title (${_escape(title)}) >>',
    for (final (index, lines) in pages.indexed) ...[
      '<< /Type /Page /Parent $_pageTree 0 R /MediaBox [0 0 595 842] '
          '/Resources << /Font << /F1 $_font 0 R >> >> '
          '/Contents ${pageIds[index] + 1} 0 R >>',
      _stream(lines),
    ],
  ];

  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (final (index, object) in objects.indexed) {
    // Every character is one byte in Latin-1, so lengths are byte offsets.
    offsets.add(out.length);
    out.write('${index + 1} 0 obj\n$object\nendobj\n');
  }
  final start = out.length;
  out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    out.write('${'$offset'.padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer\n<< /Size ${objects.length + 1} /Root $_catalog 0 R '
    '/Info $_info 0 R >>\nstartxref\n$start\n%%EOF\n',
  );
  return latin1.encode(out.toString());
}

String _stream(List<String> lines) {
  final text = [
    'BT /F1 14 Tf 20 TL 56 780 Td',
    for (final line in lines) '(${_escape(line)}) Tj T*',
    'ET',
  ].join('\n');
  return '<< /Length ${text.length} >>\nstream\n$text\nendstream';
}

String _escape(String text) {
  if (text.codeUnits.any((unit) => unit > 0xff)) {
    throw ArgumentError.value(text, 'text', 'Not Latin-1');
  }
  return text.replaceAllMapped(RegExp(r'[\\()]'), (match) => '\\${match[0]}');
}
