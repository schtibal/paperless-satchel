import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';

/// Documents for tests.
final fakeDocuments = [
  DocumentSummary(
    id: 7,
    title: 'Electricity bill',
    created: DateTime(2026, 11, 24),
    modified: DateTime.utc(2026, 11, 25, 8),
    added: DateTime.utc(2026, 11, 25, 8),
    correspondentId: 3,
    tagIds: const [5, 6],
  ),
  DocumentSummary(
    id: 8,
    title: 'Home insurance policy with a title that is too long for one line',
    created: DateTime(2026, 10, 5),
    modified: DateTime.utc(2026, 11, 25, 9),
    added: DateTime.utc(2026, 11, 25, 7),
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
]) => documentsNotifierProvider.overrideWith2(
  (query) => FakeDocuments(query, documents ?? () => fakeDocuments),
);

/// Has the documents that a test gives it, and no more.
class FakeDocuments extends DocumentsNotifier {
  FakeDocuments(super.query, this._documents);

  final FutureOr<List<DocumentSummary>> Function() _documents;

  @override
  Future<DocumentsList> build() async =>
      DocumentsList(documents: await _documents());

  /// Whether each refresh that was asked for was quiet.
  final refreshes = <bool>[];

  @override
  Future<void> refresh({bool quiet = false}) async => refreshes.add(quiet);

  /// Has these from now on, as after another page.
  void show(List<DocumentSummary> documents) =>
      state = AsyncData(DocumentsList(documents: documents));
}

/// The correspondents in the documents of every account.
Override correspondentNamesOverride([
  FutureOr<Map<int, String?>> Function()? names,
]) => correspondentNamesProvider.overrideWith(
  (ref, _) => Stream.fromFuture(() async {
    return (names ?? () => fakeCorrespondents)();
  }()),
);

/// The names in the documents of every account.
List<Override> namesOverrides() => [
  correspondentNamesOverride(),
  documentTagsProvider.overrideWith((ref, _) => Stream.value(fakeTags)),
  correspondentNameProvider.overrideWith(
    (ref, key) async => fakeCorrespondents[key.correspondentId],
  ),
  tagNameProvider.overrideWith((ref, key) async => fakeTags[key.tagId]?.name),
];
