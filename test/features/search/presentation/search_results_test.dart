import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/search/presentation/search_results.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';
import 'package:paperless_satchel/shared/whole_list_notifier.dart';

import '../../../support/fake_documents.dart';
import '../../../support/fake_documents_server.dart';
import '../../../support/fake_http_client.dart';
import '../../../support/fake_search.dart';
import '../../../support/fake_tags_server.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

class _Page extends StatefulWidget {
  const _Page({required this.text, this.onCall});

  final String text;
  final void Function(String call)? onCall;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late String text = widget.text;
  final collapsed = <SearchKind>{};

  void type(String value) => setState(() => text = value);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SearchResults(
      accountId: 'a',
      text: text,
      collapsed: {...collapsed},
      onToggle: (kind) => setState(() {
        if (!collapsed.remove(kind)) collapsed.add(kind);
      }),
      onDocument: (document) => widget.onCall?.call('document ${document.id}'),
      onAllDocuments: () => widget.onCall?.call('all documents'),
      onTag: (id) => widget.onCall?.call('tag $id'),
      onCorrespondent: (id) => widget.onCall?.call('correspondent $id'),
    ),
  );
}

void main() {
  late FakeDocumentsServer server;
  late List<String> calls;

  setUp(() {
    server = FakeDocumentsServer(manyDocuments(120));
    calls = [];
  });

  Future<void> pump(
    WidgetTester tester, {
    String text = 'document',
    FakeAllTags? tags,
    FakeAllCorrespondents? correspondents,
    Size size = const Size(412, 2000),
    bool settle = true,
  }) {
    tester.setWindow(size);
    return tester.pumpApp(
      _Page(text: text, onCall: calls.add),
      overrides: [
        server.override,
        ...searchOverrides(tags: tags, correspondents: correspondents),
      ],
      settle: settle,
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder header(String section, [int? count]) =>
      find.text(count == null ? section : _l10n.searchSection(section, count));

  _PageState page(WidgetTester tester) => tester.state(find.byType(_Page));

  FakeAllTags tagsWith({
    List<DocumentTag> items = const [],
    bool loading = false,
    bool complete = false,
    Object? error,
  }) => FakeAllTags(
    WholeListState(
      items: items,
      loading: loading,
      complete: complete,
      error: error,
    ),
  );

  group('documents', () {
    testWidgets('are five, with the number of all', (tester) async {
      await pump(tester);
      expect(header(_l10n.menuDocuments, 120), findsOneWidget);
      for (var id = 1; id <= 5; id++) {
        expect(find.text('Document $id'), findsOneWidget);
      }
      expect(find.text('Document 6'), findsNothing);
      final asked = server.http.requests.single.url.queryParameters;
      expect(asked['text'], 'document');
    });

    testWidgets('can be opened', (tester) async {
      await pump(tester);
      await tap(tester, find.text('Document 3'));
      expect(calls, ['document 3']);
    });

    testWidgets('can all be shown', (tester) async {
      await pump(tester);
      await tap(tester, find.text(_l10n.searchShowDocuments(120)));
      expect(calls, ['all documents']);
    });

    testWidgets('can also be shown when there is one', (tester) async {
      server.documents = manyDocuments(1);
      await pump(tester);
      expect(header(_l10n.menuDocuments, 1), findsOneWidget);
      await tap(tester, find.text('Show 1 document'));
      expect(calls, ['all documents']);
    });

    testWidgets('can be none', (tester) async {
      await pump(tester, text: 'zzz');
      expect(find.text(_l10n.noDocumentsMatch), findsOneWidget);
      expect(find.text(_l10n.searchShowDocuments(0)), findsNothing);
    });

    testWidgets('say that they load', (tester) async {
      server.before = (_) => Completer<void>().future;
      await pump(tester, settle: false);
      await tester.pump();
      expect(find.bySemanticsLabel(_l10n.loading), findsOneWidget);
      expect(find.text(_l10n.noDocumentsMatch), findsNothing);
      // The others do not wait.
      expect(find.text(_l10n.noTagsMatch), findsOneWidget);
    });

    for (final (status, text) in [
      (500, _l10n.documentsErrorOther),
      (null, _l10n.documentsErrorConnection),
    ]) {
      testWidgets('can be tried again after $status', (tester) async {
        server.instead = (_) => status == null
            ? throw const NoConnectionException()
            : answer(status, '{}');
        await pump(tester, text: 'tax');
        expect(find.text(text), findsOneWidget);
        // The others are there.
        expect(find.text('Tax'), findsOneWidget);
        server.instead = null;
        server.documents = manyDocuments(1);
        page(tester).type('document');
        server.instead = (_) => answer(500, '{}');
        await tester.pumpAndSettle();
        server.instead = null;
        await tap(tester, find.text(_l10n.retry));
        expect(find.text('Document 1'), findsOneWidget);
      });
    }
  });

  testWidgets('documents found before an error are not shown', (tester) async {
    await pump(tester);
    server.instead = (_) => answer(500, '{}');
    ProviderScope.containerOf(tester.element(find.byType(_Page))).invalidate(
      documentsNotifierProvider(const DocumentsQuery('a', text: 'document')),
    );
    await tester.pumpAndSettle();
    expect(find.text(_l10n.documentsErrorOther), findsOneWidget);
    expect(find.text('Document 1'), findsNothing);
  });

  group('typing', () {
    testWidgets('is a search for each text, which gives up the last one', (
      tester,
    ) async {
      server.before = (_) => Completer<void>().future;
      await pump(tester, text: 'doc', settle: false);
      await tester.pump();
      for (final text in ['docu', 'docum', 'docu']) {
        page(tester).type(text);
        await tester.pump();
        await tester.pump();
      }
      expect(
        [
          for (final request in server.http.requests)
            request.url.queryParameters['text'],
        ],
        ['doc', 'docu', 'docum', 'docu'],
      );
      expect(server.cancelled, hasLength(3));
    });

    testWidgets('never shows what an earlier search found', (tester) async {
      final first = Completer<void>();
      var requests = 0;
      server.before = (_) => ++requests == 1 ? first.future : null;
      await pump(tester, text: 'doc', settle: false);
      await tester.pump();
      page(tester).type('document 11');
      await tester.pumpAndSettle();
      expect(header(_l10n.menuDocuments, 11), findsOneWidget);
      first.complete();
      await tester.pumpAndSettle();
      expect(header(_l10n.menuDocuments, 11), findsOneWidget);
      expect(find.text('Document 1'), findsNothing);
    });

    testWidgets('changes tags and correspondents', (tester) async {
      await pump(tester, text: 'tax');
      expect(find.text('Tax'), findsOneWidget);
      page(tester).type('northw');
      await tester.pumpAndSettle();
      expect(find.text('Tax'), findsNothing);
      expect(find.text('Northwind Energy'), findsOneWidget);
    });
  });

  group('tags and correspondents', () {
    testWidgets('are found without case and diacritics', (tester) async {
      await pump(
        tester,
        text: 'MULL',
        tags: tagsWith(
          items: const [DocumentTag(id: 9, name: 'Müll')],
          complete: true,
        ),
      );
      expect(find.text('Müll'), findsOneWidget);
      expect(find.textContaining('Café Müller'), findsOneWidget);
      expect(header(_l10n.menuTags, 1), findsOneWidget);
      expect(header(_l10n.menuCorrespondents, 1), findsOneWidget);
    });

    testWidgets('can be chosen', (tester) async {
      await pump(tester, text: 'tax');
      await tap(tester, find.text('Tax'));
      await pump(tester, text: 'northwind');
      await tap(tester, find.text('Northwind Energy'));
      expect(calls, ['tag 5', 'correspondent 3']);
    });

    testWidgets('can be none', (tester) async {
      await pump(tester, text: 'zzz');
      expect(find.text(_l10n.noTagsMatch), findsOneWidget);
      expect(find.text(_l10n.noSearchCorrespondents), findsOneWidget);
    });

    testWidgets('are five until all are shown', (tester) async {
      await pump(
        tester,
        text: 'tag',
        tags: tagsWith(items: manyTags(12), complete: true),
        correspondents: FakeAllCorrespondents(
          WholeListState(
            items: [
              for (var id = 1; id < 8; id++)
                Correspondent(id: id, name: 'Tagger', documentCount: 1),
            ],
            loading: false,
            complete: true,
          ),
        ),
      );
      expect(find.text('Tag 0005'), findsOneWidget);
      expect(find.text('Tag 0006'), findsNothing);
      expect(find.text('Tagger'), findsNWidgets(5));
      await tap(tester, find.text(_l10n.searchShowAll(12)));
      expect(find.text('Tag 0012'), findsOneWidget);
      expect(find.text('Tagger'), findsNWidgets(5));
      expect(find.text(_l10n.searchShowAll(12)), findsNothing);
      await tap(tester, find.text(_l10n.searchShowAll(7)));
      expect(find.text('Tagger'), findsNWidgets(7));
    });

    testWidgets('say that more may come', (tester) async {
      await pump(
        tester,
        text: 'tax',
        tags: tagsWith(items: fakeTags.values.toList(), loading: true),
        settle: false,
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Tax'), findsOneWidget);
      expect(find.bySemanticsLabel(_l10n.loadingMore), findsOneWidget);
    });

    testWidgets('do not say so when the device has all', (tester) async {
      await pump(
        tester,
        text: 'zzz',
        tags: tagsWith(loading: true, complete: true),
      );
      expect(find.text(_l10n.noTagsMatch), findsOneWidget);
      expect(find.bySemanticsLabel(_l10n.loadingMore), findsNothing);
    });

    testWidgets('that arrive are found', (tester) async {
      final tags = tagsWith(loading: true);
      await pump(tester, text: 'tax', tags: tags, settle: false);
      await tester.pump();
      expect(find.text(_l10n.noTagsMatch), findsNothing);
      tags.become(
        WholeListState(
          items: fakeTags.values.toList(),
          loading: false,
          complete: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tax'), findsOneWidget);
    });

    for (final (Object? error, text) in [
      (const NoConnectionException(), _l10n.documentsErrorConnection),
      (const ServerErrorException(), _l10n.tagsIncomplete),
      (null, _l10n.tagsIncomplete),
    ]) {
      testWidgets('some of them can be tried again after $error', (
        tester,
      ) async {
        final tags = tagsWith(items: fakeTags.values.toList(), error: error);
        await pump(tester, text: 'tax', tags: tags);
        expect(find.text('Tax'), findsOneWidget);
        expect(find.text(text), findsOneWidget);
        await tap(tester, find.text(_l10n.retry));
        expect(tags.retries, 1);
      });
    }

    testWidgets('are enough when the device has all', (tester) async {
      await pump(
        tester,
        text: 'tax',
        tags: tagsWith(
          items: fakeTags.values.toList(),
          complete: true,
          error: const NoConnectionException(),
        ),
      );
      expect(find.text('Tax'), findsOneWidget);
      expect(find.text(_l10n.retry), findsNothing);
    });

    testWidgets('a failure of one does not affect the other', (tester) async {
      final correspondents = FakeAllCorrespondents(
        const WholeListState(loading: false, error: ServerErrorException()),
      );
      await pump(tester, text: 'tax', correspondents: correspondents);
      expect(find.text('Tax'), findsOneWidget);
      expect(find.text(_l10n.correspondentsIncomplete), findsOneWidget);
      expect(find.text(_l10n.noSearchCorrespondents), findsNothing);
      await tap(tester, find.text(_l10n.retry));
      expect(correspondents.retries, 1);
    });
  });

  group('sections', () {
    testWidgets('are in order', (tester) async {
      await pump(tester, text: 'zzz');
      final tops = [
        for (final section in [
          _l10n.menuDocuments,
          _l10n.menuTags,
          _l10n.menuCorrespondents,
        ])
          tester.getTopLeft(header(section, 0)).dy,
      ];
      expect(tops, [...tops]..sort());
    });

    testWidgets('can be collapsed, and stay so while typing', (tester) async {
      await pump(tester, text: 'tax');
      await tap(tester, header(_l10n.menuTags, 1));
      expect(find.text('Tax'), findsNothing);
      expect(find.text(_l10n.noDocumentsMatch), findsOneWidget);
      page(tester).type('health');
      await tester.pumpAndSettle();
      expect(find.text('Health'), findsNothing);
      expect(header(_l10n.menuTags, 1), findsOneWidget);
      await tap(tester, header(_l10n.menuTags, 1));
      expect(find.text('Health'), findsOneWidget);
    });

    testWidgets('say whether they are expanded', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, text: 'tax');
      final label = _l10n.searchSection(_l10n.menuTags, 1);
      Matcher says({required bool expanded}) => isSemantics(
        label: label,
        isButton: true,
        isHeader: true,
        hasExpandedState: true,
        isExpanded: expanded,
        hasTapAction: true,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        says(expanded: true),
      );
      await tap(tester, find.text(label));
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        says(expanded: false),
      );
      semantics.dispose();
    });
  });

  group('results', () {
    testLayouts(
      () => const _Page(text: 'ele'),
      overrides: () => [
        documentsOverride(),
        ...searchOverrides(
          tags: tagsWith(
            items: const [
              DocumentTag(id: 9, name: 'Elephant', color: 0xFF33A02C),
            ],
            complete: true,
          ),
        ),
      ],
      content: {...fakeDocumentText, 'Elephant'},
    );
  });

  group('results with errors', () {
    testLayouts(
      () => const _Page(text: 'zzz'),
      overrides: () => [
        documentsOverride(() => throw const NoConnectionException()),
        ...searchOverrides(
          tags: tagsWith(error: const ServerErrorException()),
          correspondents: FakeAllCorrespondents(
            const WholeListState(
              loading: false,
              error: NoConnectionException(),
            ),
          ),
        ),
      ],
    );
  });
}
