import 'dart:io';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/data/document_files_repository.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/document_file_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_view.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_documents.dart';
import '../../../support/fake_pdf_view.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// Remembers what was discarded.
class _FakeRepository implements DocumentFilesRepository {
  final discarded = <int>[];

  @override
  Future<void> discard(int documentId) async => discarded.add(documentId);

  @override
  Never document(
    int documentId, {
    required DateTime modified,
    Future<void>? cancel,
  }) => throw UnimplementedError();
}

void main() {
  const page = DocumentPage(accountId: 'a', documentId: 7);

  Future<void> pump(
    WidgetTester tester, {
    Size size = phone,
    Stream<DocumentFileState> Function(DocumentKey key)? files,
    List<Override> overrides = const [],
    bool settle = true,
  }) {
    tester.setWindow(size);
    return tester.pumpApp(
      page,
      overrides: [documentsOverride(), ...pdfOverrides(files), ...overrides],
      settle: settle,
    );
  }

  Stream<DocumentFileState> error(Object error) => Stream.error(error);

  for (final size in [phone, tablet]) {
    group('at $size', () {
      testWidgets('shows the file of the document', (tester) async {
        final keys = <DocumentKey>{};
        await pump(
          tester,
          size: size,
          files: (key) {
            keys.add(key);
            return Stream.value(fakeDocumentFile('some'));
          },
        );
        expect(tester.pdf.name, 'some');
        expect(tester.pdf.initialPage, 1);
        expect(tester.getSize(find.byType(FakePdfView)).width, size.width);
        final document = fakeDocuments.first;
        expect(keys.single, (
          accountId: 'a',
          documentId: document.id,
          modified: document.modified,
        ));
      });

      for (final (received, total, share) in [
        (0, null, null),
        (5, null, null),
        (5, 20, 0.25),
        (30, 20, 1.0),
        (0, 0, null),
      ]) {
        testWidgets('shows the progress of $received of $total', (
          tester,
        ) async {
          await pump(
            tester,
            size: size,
            files: (_) => Stream.value(
              DocumentDownloading(received: received, total: total),
            ),
            settle: false,
          );
          await tester.pump();
          final indicator = tester.widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          );
          expect(indicator.value, share);
          expect(indicator.semanticsLabel, _l10n.loading);
          expect(find.byTooltip(_l10n.closeDocument), findsOneWidget);
        });
      }

      testWidgets('shows the page number and the number of pages', (
        tester,
      ) async {
        await pump(tester, size: size);
        expect(find.text(_l10n.documentPage(1, 3)), findsNothing);
        tester.pdf.onPage(2, 1234);
        await tester.pump();
        expect(find.text('2 / 1,234'), findsOneWidget);
        expect(
          find.bySemanticsLabel(_l10n.documentPageButton(2, 1234)),
          findsOneWidget,
        );
      });

      final messages = <(Object, String, bool)>[
        (const WrongFileTypeException(), _l10n.documentTypeNotShown, false),
        (const NoPermissionException(), _l10n.documentNoPermission, false),
        (const NotFoundException(), _l10n.documentNotFound, false),
        (const NoConnectionException(), _l10n.documentsErrorConnection, true),
        (const RequestTimeoutException(), _l10n.documentsErrorConnection, true),
        (const ServerErrorException(), _l10n.documentErrorOther, true),
        (const FileSystemException('private'), _l10n.documentErrorOther, true),
      ];
      for (final (exception, text, canRetry) in messages) {
        testWidgets('says what is wrong: ${exception.runtimeType}', (
          tester,
        ) async {
          var fails = true;
          await pump(
            tester,
            size: size,
            files: (_) => fails
                ? error(exception)
                : Stream.value(fakeDocumentFile('some')),
          );
          expect(find.text(text), findsOneWidget);
          expect(find.textContaining('private'), findsNothing);
          expect(find.byType(FakePdfView), findsNothing);
          fails = false;
          if (!canRetry) {
            expect(find.text(_l10n.retry), findsNothing);
            return;
          }
          await tester.tap(find.text(_l10n.retry));
          await tester.pumpAndSettle();
          expect(find.byType(FakePdfView), findsOneWidget);
        });
      }

      testWidgets('a damaged file can be downloaded again', (tester) async {
        final repository = _FakeRepository();
        var downloads = 0;
        await pump(
          tester,
          size: size,
          files: (_) => Stream.value(fakeDocumentFile('${downloads++}')),
          overrides: [
            documentFilesRepositoryProvider.overrideWith(
              (ref, id) async => repository,
            ),
          ],
        );
        tester.pdf.onPage(1, 3);
        tester.pdfState.fail(PdfProblem.damaged);
        await tester.pumpAndSettle();
        expect(find.text(_l10n.documentDamaged), findsOneWidget);

        await tester.tap(find.text(_l10n.retry));
        await tester.pumpAndSettle();
        expect(repository.discarded, [7]);
        expect(tester.pdf.name, '1');
        expect(find.text(_l10n.documentDamaged), findsNothing);
      });

      testWidgets('a protected file cannot be shown', (tester) async {
        await pump(tester, size: size);
        tester.pdfState.fail(PdfProblem.password);
        await tester.pumpAndSettle();
        expect(find.text(_l10n.documentProtected), findsOneWidget);
        expect(find.text(_l10n.retry), findsNothing);
      });
    });
  }

  testWidgets('opening info keeps the page', (tester) async {
    await pump(tester, size: tablet);
    tester.pdf.onPage(2, 3);
    final before = tester.pdfState;
    await tester.tap(find.byTooltip(_l10n.documentInfo));
    await tester.pumpAndSettle();
    expect(tester.pdfState, same(before));
    expect(find.text('2 / 3'), findsOneWidget);
  });

  testWidgets('turning the device keeps the page', (tester) async {
    await pump(tester);
    tester.pdf.onPage(2, 3);
    final before = tester.pdfState;
    tester.setWindow(Size(phone.height, phone.width));
    await tester.pumpAndSettle();
    expect(tester.pdfState, same(before));
    expect(find.text('2 / 3'), findsOneWidget);
  });

  testWidgets('a newer version replaces the file and keeps the page', (
    tester,
  ) async {
    final files = StreamController<DocumentFileState>();
    addTearDown(() => unawaited(files.close()));
    files.add(fakeDocumentFile('old'));
    await pump(tester, files: (_) => files.stream);
    tester.pdf.onPage(2, 3);
    final before = tester.pdfState;
    files.add(fakeDocumentFile('new'));
    await tester.pumpAndSettle();
    expect(tester.pdf.name, 'new');
    expect(tester.pdf.initialPage, 2);
    expect(tester.pdfState, isNot(same(before)));
  });

  testWidgets('a list that is loaded again keeps the page', (tester) async {
    var hour = 8;
    tester.setWindow(phone);
    await tester.pumpApp(
      page,
      overrides: [
        documentsOverride(
          () => [
            fakeDocuments.first.copyWith(
              modified: DateTime.utc(2026, 11, 25, hour++),
            ),
          ],
        ),
        ...pdfOverrides(),
      ],
    );
    tester.pdf.onPage(2, 3);
    await tester.pump();
    ProviderScope.containerOf(tester.element(find.byType(DocumentPage)))
        .invalidate(documentsNotifierProvider(const DocumentsQuery('a')));
    await tester.pumpAndSettle();
    expect(hour, 10);
    expect(tester.pdf.initialPage, 2);
  });

  group('with a page,', () {
    testLayouts(
      () => page,
      overrides: () => [documentsOverride(), ...pdfOverrides()],
      content: fakeDocumentText,
      open: (tester) async {
        tester.pdf.onPage(2, 3);
        await tester.pumpAndSettle();
      },
    );
  });

  for (final problem in PdfProblem.values) {
    group('with the problem ${problem.name},', () {
      testLayouts(
        () => page,
        overrides: () => [documentsOverride(), ...pdfOverrides()],
        content: fakeDocumentText,
        open: (tester) async {
          tester.pdfState.fail(problem);
          await tester.pumpAndSettle();
        },
      );
    });
  }

  group('with an error,', () {
    testLayouts(
      () => page,
      overrides: () => [
        documentsOverride(),
        ...pdfOverrides((_) => error(const WrongFileTypeException())),
      ],
      content: fakeDocumentText,
    );
  });

  group('while it loads,', () {
    testLayouts(
      () => page,
      overrides: () => [
        documentsOverride(),
        ...pdfOverrides((_) => Stream.value(const DocumentDownloading())),
      ],
      content: fakeDocumentText,
      settle: false,
    );
  });
}
