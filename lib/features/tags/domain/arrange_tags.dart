import 'package:paperless_satchel/core/text/fold.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/domain/tag_sort.dart';

/// Those whose name contains [text], in the order of [sort]. Case and diacritics
/// do not matter.
List<DocumentTag> arrangeTags(
  Iterable<DocumentTag> tags, {
  String text = '',
  TagSort sort = const TagSort(),
}) {
  final folded = fold(text.trim());
  final found = [
    for (final tag in tags)
      if (fold(tag.name) case final name when name.contains(folded))
        (tag: tag, name: name),
  ]..sort((a, b) => _compare(a, b, sort));
  return [for (final match in found) match.tag];
}

/// With its folded name, which is computed once and not for each comparison.
typedef _Folded = ({DocumentTag tag, String name});

int _compare(_Folded a, _Folded b, TagSort sort) {
  final byName = _compareNames(a, b);
  switch (sort.key) {
    case TagSortKey.name:
      return sort.descending ? -byName : byName;
    case TagSortKey.documentCount:
      final (first, second) = (a.tag.documentCount, b.tag.documentCount);
      if (first == second) return byName;
      if (first == null) return 1;
      if (second == null) return -1;
      final order = first.compareTo(second);
      return sort.descending ? -order : order;
  }
}

int _compareNames(_Folded a, _Folded b) {
  final folded = a.name.compareTo(b.name);
  if (folded != 0) return folded;
  final exact = a.tag.name.compareTo(b.tag.name);
  return exact != 0 ? exact : a.tag.id.compareTo(b.tag.id);
}
