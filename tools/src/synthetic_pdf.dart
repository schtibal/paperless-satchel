import 'dart:convert';
import 'dart:typed_data';

const _catalog = 1;
const _pageTree = 2;
const _font = 3;
const _info = 4;
const _firstPage = 5;

/// A rectangle on a page, in points from its bottom left corner.
typedef PdfArea = ({double left, double bottom, double right, double top});

/// A link on a page: to a page counted from 0, to a destination by [name],
/// or to an address.
class PdfTestLink {
  const PdfTestLink(this.area, {this.page, this.name, this.uri});

  final PdfArea area;
  final int? page;
  final String? name;
  final String? uri;
}

/// An entry of the outline, leading to a page counted from 0.
class PdfTestOutline {
  const PdfTestOutline(this.title, this.page, {this.children = const []});

  final String title;
  final int page;
  final List<PdfTestOutline> children;
}

/// Builds a small A4 PDF with one text line per entry in each of [pages].
///
/// [links] are by the index of their page. [names] are named destinations,
/// leading to pages counted from 0; a name may lead to a page that does not
/// exist, for tests of broken references.
///
/// Only text that Latin-1 can hold, because the fonts are built in.
Uint8List buildPdf({
  required String title,
  required List<List<String>> pages,
  Map<int, List<PdfTestLink>> links = const {},
  List<PdfTestOutline> outline = const [],
  Map<String, int> names = const {},
}) {
  final pageIds = [for (var i = 0; i < pages.length; i++) _firstPage + 2 * i];
  final kids = pageIds.map((id) => '$id 0 R').join(' ');

  // What comes after the pages, numbered on from them.
  final more = _Objects(_firstPage + 2 * pages.length);

  String destination(int page) => page < pageIds.length
      ? '[${pageIds[page]} 0 R /Fit]'
      // A page that does not exist, for broken references.
      : '[$page]';

  final annotations = <int, List<int>>{
    for (final MapEntry(key: page, value: pageLinks) in links.entries)
      page: [
        for (final link in pageLinks)
          more.add(
            '<< /Type /Annot /Subtype /Link /Rect [${_area(link.area)}] '
            '/Border [0 0 0] ${_target(link, destination)} >>',
          ),
      ],
  };
  final outlineRoot = outline.isEmpty
      ? null
      : _addOutline(outline, more, destination);

  final catalog = [
    '/Type /Catalog /Pages $_pageTree 0 R',
    if (outlineRoot != null) '/Outlines $outlineRoot 0 R',
    if (names.isNotEmpty)
      '/Dests << ${[for (final MapEntry(:key, :value) in names.entries) '/$key ${destination(value)}'].join(' ')} >>',
  ].join(' ');

  final objects = [
    '<< $catalog >>',
    '<< /Type /Pages /Kids [$kids] /Count ${pages.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding >>',
    '<< /Title (${_escape(title)}) >>',
    for (final (index, lines) in pages.indexed) ...[
      '<< /Type /Page /Parent $_pageTree 0 R /MediaBox [0 0 595 842] '
          '/Resources << /Font << /F1 $_font 0 R >> >> '
          '${switch (annotations[index]) {
            final ids? => '/Annots [${ids.map((id) => '$id 0 R').join(' ')}] ',
            null => '',
          }}'
          '/Contents ${pageIds[index] + 1} 0 R >>',
      _stream(lines),
    ],
    ...more.all,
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

String _area(PdfArea area) => [
  area.left,
  area.bottom,
  area.right,
  area.top,
].map((value) => value.round()).join(' ');

String _target(PdfTestLink link, String Function(int page) destination) {
  if (link.uri case final uri?) {
    return '/A << /S /URI /URI (${_escape(uri)}) >>';
  }
  if (link.name case final name?) return '/Dest (${_escape(name)})';
  return '/Dest ${destination(link.page ?? 0)}';
}

/// Objects with numbers from [first], which can be filled in later.
class _Objects {
  _Objects(this.first);

  final int first;
  final all = <String>[];

  /// Adds [object], and returns its number.
  int add(String object) {
    all.add(object);
    return first + all.length - 1;
  }

  void set(int id, String object) => all[id - first] = object;
}

/// Adds the outline, and returns the number of its root.
int _addOutline(
  List<PdfTestOutline> entries,
  _Objects objects,
  String Function(int page) destination,
) {
  // Filled in when the numbers of its entries are known.
  final root = objects.add('');
  final (first, last, count) = _addEntries(entries, root, objects, destination);
  objects.set(
    root,
    '<< /Type /Outlines /First $first 0 R /Last $last 0 R /Count $count >>',
  );
  return root;
}

/// Adds [entries] below [parent]. Returns the first, the last, and how many
/// there are with all below them.
(int, int, int) _addEntries(
  List<PdfTestOutline> entries,
  int parent,
  _Objects objects,
  String Function(int page) destination,
) {
  final ids = [for (final _ in entries) objects.add('')];
  var count = entries.length;
  for (final (index, entry) in entries.indexed) {
    final children = entry.children.isEmpty
        ? null
        : _addEntries(entry.children, ids[index], objects, destination);
    if (children != null) count += children.$3;
    objects.set(
      ids[index],
      [
        '<< /Title (${_escape(entry.title)}) /Parent $parent 0 R',
        if (index > 0) '/Prev ${ids[index - 1]} 0 R',
        if (index < ids.length - 1) '/Next ${ids[index + 1]} 0 R',
        if (children case (final first, final last, final below))
          '/First $first 0 R /Last $last 0 R /Count $below',
        '/Dest ${destination(entry.page)} >>',
      ].join(' '),
    );
  }
  return (ids.first, ids.last, count);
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
