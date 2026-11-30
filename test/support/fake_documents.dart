import 'dart:async';

import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_provider.dart';

/// Documents for tests.
final fakeDocuments = [
  DocumentSummary(
    id: 7,
    title: 'Electricity bill',
    created: DateTime(2026, 11, 24),
    modified: DateTime.utc(2026, 11, 25, 8),
  ),
  DocumentSummary(
    id: 8,
    title: 'Home insurance policy with a title that is too long for one line',
    created: DateTime(2026, 10, 5),
    modified: DateTime.utc(2026, 11, 25, 9),
  ),
];

/// What the pages show of [fakeDocuments] that is not translated.
final fakeDocumentText = {
  for (final document in fakeDocuments) document.title,
  'Nov 24, 2026',
  'Oct 5, 2026',
};

/// The documents of every account.
Override documentsOverride([
  FutureOr<List<DocumentSummary>> Function()? documents,
]) => documentsProvider.overrideWith((ref, _) async {
  final items = await (documents ?? () => fakeDocuments)();
  return ResultPage(items: items, count: items.length, hasNext: false);
});
