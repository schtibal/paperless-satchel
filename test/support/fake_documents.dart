import 'dart:async';

import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';

/// Documents for tests.
final fakeDocuments = [
  DocumentSummary(
    id: 7,
    title: 'Electricity bill',
    created: DateTime(2026, 11, 24),
    modified: DateTime.utc(2026, 11, 25, 8),
    correspondentId: 3,
    tagIds: const [5, 6],
  ),
  DocumentSummary(
    id: 8,
    title: 'Home insurance policy with a title that is too long for one line',
    created: DateTime(2026, 10, 5),
    modified: DateTime.utc(2026, 11, 25, 9),
  ),
];

/// The correspondents of [fakeDocuments].
const fakeCorrespondents = {3: 'Northwind Energy'};

/// The tags of [fakeDocuments].
const fakeTags = {
  5: DocumentTag(id: 5, name: 'Tax', color: 0xFFE31A1C),
  6: DocumentTag(id: 6, name: 'Health', color: 0xFFFFFF99),
};

/// What the pages show of [fakeDocuments] that is not translated.
final fakeDocumentText = {
  for (final document in fakeDocuments) document.title,
  'Nov 24, 2026',
  'Oct 5, 2026',
  ...fakeCorrespondents.values,
  for (final tag in fakeTags.values) tag.name,
};

/// The documents of every account.
Override documentsOverride([
  FutureOr<List<DocumentSummary>> Function()? documents,
]) => documentsProvider.overrideWith((ref, _) async {
  final items = await (documents ?? () => fakeDocuments)();
  return ResultPage(items: items, count: items.length, hasNext: false);
});

/// The correspondents in the documents of every account.
Override correspondentNamesOverride([
  FutureOr<Map<int, String>> Function()? names,
]) => correspondentNamesProvider.overrideWith(
  (ref, _) => Stream.fromFuture(() async {
    return (names ?? () => fakeCorrespondents)();
  }()),
);

/// The names in the documents of every account.
List<Override> namesOverrides() => [
  correspondentNamesOverride(),
  documentTagsProvider.overrideWith((ref, _) async => fakeTags),
  correspondentNameProvider.overrideWith(
    (ref, key) async => fakeCorrespondents[key.correspondentId],
  ),
];
