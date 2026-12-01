import 'package:paperless_satchel/core/text/fold.dart';

/// How many characters a search needs.
const minSearchLength = 3;

/// What to search for when [input] is in the box. Null if that is too short.
String? searchText(String input) {
  final text = input.trim();
  return text.runes.length < minSearchLength ? null : text;
}

/// Those of [items] whose name contains [text], by name. Case and diacritics do
/// not matter.
List<T> matchingNames<T>(
  Iterable<T> items,
  String text, {
  required String Function(T item) nameOf,
  required int Function(T item) idOf,
}) {
  final folded = fold(text);
  final found = [
    for (final item in items)
      if (fold(nameOf(item)) case final name when name.contains(folded))
        (item: item, name: name),
  ];
  found.sort((a, b) {
    final byFolded = a.name.compareTo(b.name);
    if (byFolded != 0) return byFolded;
    final exact = nameOf(a.item).compareTo(nameOf(b.item));
    return exact != 0 ? exact : idOf(a.item).compareTo(idOf(b.item));
  });
  return [for (final match in found) match.item];
}
