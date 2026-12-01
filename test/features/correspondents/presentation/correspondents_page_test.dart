import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

import '../../../support/fake_correspondents.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

void main() {
  final opened = <int>[];
  CorrespondentsPage page() =>
      CorrespondentsPage(accountId: 'a', onOpen: opened.add);

  setUp(opened.clear);

  Future<void> pump(
    WidgetTester tester, {
    FakeCorrespondents? fake,
    Size size = phone,
    bool settle = true,
  }) {
    tester.setWindow(size);
    return tester.pumpApp(
      page(),
      overrides: [correspondentsOverride(fake)],
      settle: settle,
    );
  }

  for (final size in [phone, tablet]) {
    testWidgets('lists the correspondents at $size', (tester) async {
      await pump(tester, size: size);
      expect(find.text(_l10n.menuCorrespondents), findsOneWidget);
      for (final item in fakeCorrespondentList) {
        expect(find.text(item.name), findsOneWidget);
      }
      expect(find.text('1,200 documents'), findsOneWidget);
      expect(find.text('1 document'), findsOneWidget);
      expect(find.text('0 documents'), findsOneWidget);
      expect(find.text('Nov 24, 2026'), findsOneWidget);
      expect(find.textContaining('2026'), findsNWidgets(2));
    });
  }

  testWidgets('is sorted by name', (tester) async {
    await pump(tester);
    final tops = [
      for (final id in [4, 5, 3])
        tester
            .getTopLeft(
              find.text(
                fakeCorrespondentList.firstWhere((item) => item.id == id).name,
              ),
            )
            .dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('offers the menu when it is hidden', (tester) async {
    await pump(tester);
    expect(find.byType(ShowMenuButton), findsOneWidget);
    await pump(tester, size: tablet);
    expect(find.byType(ShowMenuButton), findsNothing);
  });

  testWidgets('the icon shows the documents of its correspondent', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(
      find.byTooltip(_l10n.correspondentDocuments('Northwind Energy')),
    );
    expect(opened, [3]);
  });

  testWidgets('a correspondent is read out as a whole', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    final label = tester.getSemantics(find.text('Northwind Energy')).label;
    expect(label, contains('1,200 documents'));
    expect(label, contains(_l10n.lastDocumentLabel('Nov 24, 2026')));
    semantics.dispose();
  });

  for (final (size, least) in [
    (phone, 15),
    (tablet, 12),
    (Size(320, 568), 10),
  ]) {
    testWidgets('starts with two screens of $size, once', (tester) async {
      final fake = FakeCorrespondents(
        all: [
          for (var id = 0; id < 500; id++)
            Correspondent(id: id, name: 'Name $id', documentCount: 1),
        ],
      );
      await pump(tester, fake: fake, size: size);
      final seen = find
          .textContaining('Name')
          .evaluate()
          .where(
            (element) =>
                tester.getRect(find.byWidget(element.widget)).top < size.height,
          )
          .length;
      expect(fake.firstCounts.single, greaterThanOrEqualTo(2 * seen - 1));
      expect(fake.firstCounts.single, greaterThanOrEqualTo(least));
      expect(fake.firstCounts.single, lessThanOrEqualTo(3 * seen));

      tester.setWindow(tablet);
      await tester.pumpAndSettle();
      expect(fake.firstCounts, hasLength(1));
    });
  }

  group('while loading,', () {
    testWidgets('says so when there is nothing yet', (tester) async {
      await pump(
        tester,
        fake: FakeCorrespondents(all: [], loading: true),
        settle: false,
      );
      expect(find.bySemanticsLabel(_l10n.loading), findsOneWidget);
      expect(find.text(_l10n.noCorrespondents), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('indicates that more is coming, over the list', (tester) async {
      await pump(tester);
      final before = tester.getTopLeft(find.text('Nobody'));
      await pump(
        tester,
        fake: FakeCorrespondents(loading: true),
        settle: false,
      );
      expect(find.bySemanticsLabel(_l10n.loadingMore), findsOneWidget);
      expect(tester.getTopLeft(find.text('Nobody')), before);
    });

    testWidgets('does not say yet that nothing matches', (tester) async {
      final fake = FakeCorrespondents(loading: true);
      await pump(tester, fake: fake, settle: false);
      fake.filterBy(const CorrespondentFilter(name: 'zzz'));
      await tester.pump();
      expect(find.text(_l10n.noCorrespondentsMatch), findsNothing);
      expect(find.bySemanticsLabel(_l10n.loading), findsOneWidget);
    });
  });

  testWidgets('says that there are none', (tester) async {
    await pump(tester, fake: FakeCorrespondents(all: []));
    expect(find.text(_l10n.noCorrespondents), findsOneWidget);
    expect(find.text(_l10n.retry), findsNothing);
  });

  testWidgets('says that none match', (tester) async {
    final fake = FakeCorrespondents();
    await pump(tester, fake: fake);
    fake.filterBy(const CorrespondentFilter(name: 'zzz'));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.noCorrespondentsMatch), findsOneWidget);
    expect(find.text(_l10n.noCorrespondents), findsNothing);
  });

  for (final (Object error, text) in [
    (const NoConnectionException(), _l10n.correspondentsErrorConnection),
    (const RequestTimeoutException(), _l10n.correspondentsErrorConnection),
    (const ServerErrorException(), _l10n.correspondentsErrorOther),
    (Exception('private'), _l10n.correspondentsErrorOther),
  ]) {
    testWidgets('with nothing, can retry after ${error.runtimeType}', (
      tester,
    ) async {
      final fake = FakeCorrespondents(all: [], complete: false, error: error);
      await pump(tester, fake: fake);
      expect(find.text(text), findsOneWidget);
      await tester.tap(find.text(_l10n.retry));
      expect(fake.retries, 1);
    });
  }

  for (final (Object? error, complete, text) in [
    (const NoConnectionException(), true, _l10n.correspondentsOffline),
    (const RequestTimeoutException(), true, _l10n.correspondentsOffline),
    (
      const NoConnectionException(),
      false,
      _l10n.correspondentsOfflineIncomplete,
    ),
    (const ServerErrorException(), true, _l10n.correspondentsNotUpdated),
    (const ServerErrorException(), false, _l10n.correspondentsIncomplete),
    (null, false, _l10n.correspondentsIncomplete),
  ]) {
    testWidgets('below the list, can retry after '
        '${error.runtimeType}, complete: $complete', (tester) async {
      await pump(tester);
      final before = tester.getTopLeft(find.text('Nobody'));
      final fake = FakeCorrespondents(complete: complete, error: error);
      await pump(tester, fake: fake);
      expect(find.text('Northwind Energy'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Nobody')), before);
      expect(find.text(text), findsOneWidget);
      await tester.tap(find.text(_l10n.retry));
      expect(fake.retries, 1);
    });
  }

  testWidgets('says nothing below a list that is there', (tester) async {
    await pump(tester);
    expect(find.text(_l10n.retry), findsNothing);
  });

  testWidgets('the last one clears the system bar', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 48);
    final fake = FakeCorrespondents(
      all: [
        for (var id = 0; id < 60; id++)
          Correspondent(id: id, name: 'Name ${100 + id}', documentCount: 1),
      ],
    );
    await pump(tester, fake: fake);
    await tester.drag(find.byType(ListView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('Name 159')).dy,
      lessThanOrEqualTo(phone.height - 48),
    );
  });

  testLayouts(
    page,
    overrides: () => [correspondentsOverride()],
    content: fakeCorrespondentText,
  );

  group('with a message below the list,', () {
    testLayouts(
      page,
      overrides: () => [
        correspondentsOverride(
          FakeCorrespondents(
            complete: false,
            error: const NoConnectionException(),
          ),
        ),
      ],
      content: fakeCorrespondentText,
    );
  });

  group('with an error,', () {
    testLayouts(
      page,
      overrides: () => [
        correspondentsOverride(
          FakeCorrespondents(all: [], error: const NoConnectionException()),
        ),
      ],
    );
  });

  testWidgets('no text is cut off by the height of its row, when large', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    final name = tester.getRect(find.text('Nobody'));
    final count = tester.getRect(find.text('0 documents'));
    final next = tester.getRect(find.text('Northwind Energy'));
    expect(count.top, greaterThanOrEqualTo(name.bottom));
    expect(next.top, greaterThanOrEqualTo(count.bottom));
    expect(
      tester.widget<Text>(find.text('1,200 documents')).strutStyle,
      isNotNull,
    );
  });
}
