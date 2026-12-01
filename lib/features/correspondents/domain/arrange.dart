import 'package:paperless_satchel/core/text/fold.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';

/// Those that [filter] lets through, in the order of [sort].
List<Correspondent> arrange(
  Iterable<Correspondent> correspondents, {
  CorrespondentFilter filter = const CorrespondentFilter(),
  CorrespondentSort sort = const CorrespondentSort(),
}) {
  final text = fold(filter.name.trim());
  final found = [
    for (final correspondent in correspondents)
      if (_Folded(correspondent) case final folded
          when folded.name.contains(text) && _passes(correspondent, filter))
        folded,
  ]..sort((a, b) => _compare(a, b, sort));
  return [for (final folded in found) folded.correspondent];
}

bool _passes(Correspondent correspondent, CorrespondentFilter filter) {
  final count = correspondent.documentCount;
  if (filter.minCount case final min? when count < min) return false;
  if (filter.maxCount case final max? when count > max) return false;
  if (filter.from == null && filter.to == null) return true;
  final last = correspondent.lastDocument;
  if (last == null) return false;
  if (filter.from case final from? when last.isBefore(from)) return false;
  if (filter.to case final to? when last.isAfter(to)) return false;
  return true;
}

int _compare(_Folded a, _Folded b, CorrespondentSort sort) {
  final byName = a.compareName(b);
  final (first, second) = (a.correspondent, b.correspondent);
  final int order;
  switch (sort.key) {
    case CorrespondentSortKey.name:
      return sort.descending ? -byName : byName;
    case CorrespondentSortKey.documentCount:
      order = first.documentCount.compareTo(second.documentCount);
    case CorrespondentSortKey.lastDocument:
      final (firstDate, secondDate) = (first.lastDocument, second.lastDocument);
      if (firstDate == null && secondDate == null) return byName;
      if (firstDate == null) return 1;
      if (secondDate == null) return -1;
      order = firstDate.compareTo(secondDate);
  }
  if (order == 0) return byName;
  return sort.descending ? -order : order;
}

/// Folds the name once, and not for each comparison.
class _Folded {
  _Folded(this.correspondent) : name = fold(correspondent.name);

  final Correspondent correspondent;
  final String name;

  int compareName(_Folded other) {
    final folded = name.compareTo(other.name);
    if (folded != 0) return folded;
    final (first, second) = (correspondent, other.correspondent);
    final exact = first.name.compareTo(second.name);
    return exact != 0 ? exact : first.id.compareTo(second.id);
  }
}
