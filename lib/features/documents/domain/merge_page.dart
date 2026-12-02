import 'package:paperless_satchel/features/documents/domain/document_summary.dart';

/// Puts a page from the server in place of the documents that it covers in
/// [shown]: those between its first and last. The first page also covers all
/// before it, and the last all after it. Returns the documents, and how many of
/// them the page and those before it have confirmed.
///
/// Documents added or deleted in the meantime move others between pages, so a
/// page can repeat some, or leave a gap that stays as it was.
(List<DocumentSummary>, int) mergePage(
  List<DocumentSummary> shown,
  List<DocumentSummary> page, {
  required bool first,
  required bool last,
}) {
  final ids = <int>{};
  // The server can repeat one while documents are added.
  final arrived = [
    for (final document in page)
      if (ids.add(document.id)) document,
  ];
  if (arrived.isEmpty) return first ? (const [], 0) : (shown, shown.length);
  final rest = [
    for (final document in shown)
      if (!ids.contains(document.id)) document,
  ];
  final before = [
    if (!first)
      for (final document in rest)
        if (document.isBefore(arrived.first)) document,
  ];
  final after = [
    if (!last)
      for (final document in rest)
        if (arrived.last.isBefore(document)) document,
  ];
  return ([...before, ...arrived, ...after], before.length + arrived.length);
}
