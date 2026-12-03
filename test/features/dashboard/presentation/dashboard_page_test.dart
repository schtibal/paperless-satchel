import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/dashboard/presentation/dashboard_page.dart';
import 'package:paperless_satchel/features/dashboard/domain/statistics.dart';
import 'package:paperless_satchel/features/dashboard/presentation/statistics_notifier.dart';
import 'package:paperless_satchel/features/dashboard/presentation/statistics_section.dart';
import 'package:paperless_satchel/features/dashboard/presentation/view_section.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/document_items.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/view_page.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/domain/server_user.dart';
import 'package:paperless_satchel/features/saved_views/domain/view_settings.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_documents.dart';
import '../../../support/fake_field_names.dart';
import '../../../support/fake_saved_views.dart';
import '../../../support/fake_statistics.dart';
import '../../../support/fake_views.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_home.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// Unpaid (list), Taxes (compact, one document) and Bills (title and ASN), in
/// that order.
final _views = [
  for (final view in fakeSavedViews)
    switch (view.id) {
      7 => view.copyWith(displayMode: 'smallCards', pageSize: 1),
      4 => view.copyWith(displayFields: ['title', 'correspondent']),
      _ => view,
    },
];

final _state = fakeViewsState.copyWith(
  views: _views,
  settings: fakeViewsState.settings.copyWith(
    dashboardIds: [7, 4, 9],
    dashboardOrder: [9, 7],
  ),
  user: const ServerUser(displayName: 'Jane'),
);

void main() {
  late GoRouter router;
  late List<FakeSavedViews> views;
  late List<FakeStatisticsNotifier> statistics;

  Future<void> pump(
    WidgetTester tester, {
    Size size = tablet,
    SavedViewsState? state,
    StatisticsState? statisticsState,
    Override? documents,
  }) async {
    views = [];
    statistics = [];
    (router: router, lock: _, start: _) = await tester.pumpHome(
      size,
      dashboard: true,
      savedViews: savedViewsOverrides(
        views: (_) => state ?? _state,
        created: views.add,
      ),
      statistics: statisticsOverride(
        state:
            statisticsState ??
            const StatisticsState(
              statistics: fakeStatistics,
              read: true,
              fetched: true,
            ),
        created: statistics.add,
      ),
      documentsOverride: documents,
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<bool> back(WidgetTester tester) async {
    final handled = await router.routerDelegate.popRoute();
    await tester.pumpAndSettle();
    return handled;
  }

  /// The section of the view with [name].
  Finder section(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(ViewSection));

  Finder inSection(String name, Finder finder) =>
      find.descendant(of: section(name), matching: finder);

  testWidgets('the app starts on it, and the menu has it first', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(router.state.uri.path, '/accounts/a/dashboard');
    final menu = find.byType(SidePanel);
    final dashboard = find.descendant(
      of: menu,
      matching: find.text(_l10n.menuDashboard),
    );
    final documents = find.descendant(
      of: menu,
      matching: find.text(_l10n.menuDocuments),
    );
    expect(
      tester.getTopLeft(dashboard).dy,
      lessThan(tester.getTopLeft(documents).dy),
    );
  });

  testWidgets('greets the user by name, or without one', (tester) async {
    await pump(tester);
    expect(find.text(_l10n.dashboardGreeting('Jane')), findsOneWidget);
    await pump(tester, state: _state.copyWith(user: const ServerUser()));
    expect(find.text(_l10n.dashboardWelcome), findsOneWidget);
  });

  testWidgets('has the dashboard views in the user\'s order', (tester) async {
    await pump(tester);
    final names = ['Unpaid', 'Taxes', 'Bills'];
    final tops = [
      for (final name in names) tester.getTopLeft(section(name)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(
      section('Everything about the house, the garden and the garage'),
      findsNothing,
    );
    expect(
      inSection('Unpaid', find.byIcon(Icons.inbox_outlined)),
      findsOneWidget,
    );
    expect(inSection('Unpaid', find.text('1,204')), findsOneWidget);
  });

  testWidgets('each view has its mode, fields and number of documents', (
    tester,
  ) async {
    await pump(tester);
    // No mode: a table, with the dashboard's fields.
    expect(inSection('Unpaid', find.byType(DocumentRow)), findsNWidgets(2));
    expect(
      inSection('Unpaid', find.text('Nov 24, 2026 · Northwind Energy')),
      findsOneWidget,
    );
    expect(inSection('Unpaid', find.text('Tax')), findsOneWidget);
    // Small cards, one document.
    expect(inSection('Taxes', find.byType(DocumentCompactRow)), findsOneWidget);
    // Its own fields.
    expect(inSection('Bills', find.text('Northwind Energy')), findsOneWidget);
    expect(inSection('Bills', find.text('Tax')), findsNothing);
  });

  testWidgets('a name has the room that the button leaves', (tester) async {
    await pump(tester, size: phone);
    final card = tester.getRect(section('Taxes').first);
    final name = tester.getRect(inSection('Taxes', find.text('Taxes')));
    final button = tester.getRect(
      inSection('Taxes', find.text(_l10n.dashboardShowAll)),
    );
    // On one line, and the button at the end.
    expect(name.height, lessThan(40));
    expect(card.right - button.right, lessThan(40));
  });

  testWidgets('show all opens the view, and back returns', (tester) async {
    await pump(tester);
    await tap(tester, inSection('Taxes', find.text(_l10n.dashboardShowAll)));
    expect(find.byType(ViewPage), findsOneWidget);
    expect(router.state.uri.path, '/accounts/a/views/7');
    expect(await back(tester), isTrue);
    expect(find.byType(DashboardPage), findsOneWidget);
  });

  testWidgets('a document opens, and back returns', (tester) async {
    await pump(tester);
    await tap(tester, inSection('Unpaid', find.text('Electricity bill')));
    expect(find.byType(DocumentPage), findsOneWidget);
    expect(router.state.uri.path, '/accounts/a/dashboard/views/9/documents/7');
    expect(await back(tester), isTrue);
    expect(find.byType(DashboardPage), findsOneWidget);
  });

  testWidgets('back leaves the app; from the documents it returns here', (
    tester,
  ) async {
    await pump(tester);
    expect(await back(tester), isFalse);
    await tap(
      tester,
      find.descendant(
        of: find.byType(SidePanel),
        matching: find.text(_l10n.menuDocuments),
      ),
    );
    expect(find.byType(DocumentsPage), findsOneWidget);
    expect(await back(tester), isTrue);
    expect(find.byType(DashboardPage), findsOneWidget);
  });

  testWidgets('a view that fails says so, and the others are shown', (
    tester,
  ) async {
    await pump(
      tester,
      documents: documentsNotifierProvider.overrideWith2(
        (DocumentsQuery query) => FakeDocuments(query, () {
          if (query.viewId == 7) throw const NoConnectionException();
          if (query.viewId == 4) throw const UnknownFilterRuleException(99);
          return fakeDocuments;
        }),
      ),
    );
    expect(
      inSection('Taxes', find.text(_l10n.documentsErrorConnection)),
      findsOneWidget,
    );
    expect(inSection('Taxes', find.text(_l10n.retry)), findsOneWidget);
    expect(
      inSection('Bills', find.text(_l10n.savedViewUnknownRule)),
      findsOneWidget,
    );
    expect(inSection('Unpaid', find.text('Electricity bill')), findsOneWidget);
  });

  testWidgets('without saved views, says where they are made', (tester) async {
    await pump(
      tester,
      state: const SavedViewsState(read: true, loading: false),
    );
    expect(find.text(_l10n.dashboardNoViews), findsOneWidget);
  });

  testWidgets('without dashboard views, says where they are chosen', (
    tester,
  ) async {
    await pump(tester, state: _state.copyWith(settings: const ViewSettings()));
    expect(find.text(_l10n.dashboardNoneChosen), findsOneWidget);
  });

  testWidgets('offline, says that it is from the device', (tester) async {
    await pump(
      tester,
      state: _state.copyWith(
        fetched: false,
        error: () => const NoConnectionException(),
      ),
    );
    expect(find.text(_l10n.dashboardOffline), findsOneWidget);
    expect(find.text('Electricity bill'), findsWidgets);
  });

  group('statistics', () {
    testWidgets('are shown', (tester) async {
      await pump(tester);
      await tester.ensureVisible(find.text(_l10n.statisticsTitle));
      for (final (name, value) in [
        (_l10n.statisticsInbox, '3'),
        (_l10n.statisticsTotal, '1,204'),
        (_l10n.statisticsCharacters, '98,765'),
        (_l10n.statisticsAsn, '42'),
      ]) {
        expect(
          find.widgetWithText(ListTile, name),
          findsOneWidget,
          reason: name,
        );
        expect(
          find.descendant(
            of: find.widgetWithText(ListTile, name),
            matching: find.text(value),
          ),
          findsOneWidget,
          reason: name,
        );
      }
      expect(find.text(_l10n.statisticsFileType('PDF', '75%')), findsOneWidget);
      expect(find.text(_l10n.statisticsFileType('PNG', '25%')), findsOneWidget);
    });

    testWidgets('the share of each file type is a part of a bar', (
      tester,
    ) async {
      await pump(tester, size: phone);
      await tester.ensureVisible(find.text(_l10n.statisticsFileTypes));
      await tester.pumpAndSettle();
      final parts = find.descendant(
        of: find.byType(StatisticsSection),
        matching: find.byType(ColoredBox),
      );
      final widths = [
        for (final element in parts.evaluate())
          tester.getSize(find.byWidget(element.widget)).width,
      ];
      expect(widths, hasLength(2));
      expect(widths.first / widths.last, closeTo(3, 0.1));
      expect(tester.getSize(parts.first).height, greaterThan(0));
    });

    testWidgets('the ASN is a number without separators', (tester) async {
      await pump(
        tester,
        statisticsState: const StatisticsState(
          statistics: Statistics(documentsTotal: 1, currentAsn: 1002),
          read: true,
        ),
      );
      expect(find.text('1002'), findsOneWidget);
    });

    testWidgets('each is read on its own', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      await tester.ensureVisible(find.text(_l10n.statisticsCharacters));
      expect(
        find.semantics.byLabel(
          _l10n.statisticsValue(_l10n.statisticsCharacters, '98,765'),
        ),
        findsOneWidget,
      );
      expect(
        find.semantics.byLabel(
          _l10n.statisticsValue(_l10n.statisticsAsn, '42'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('are not there when the user may not see them', (tester) async {
      await pump(
        tester,
        statisticsState: const StatisticsState(read: true, fetched: true),
      );
      expect(find.text(_l10n.statisticsTitle), findsNothing);
    });

    testWidgets('the total opens the documents', (tester) async {
      await pump(tester);
      await tap(tester, find.text(_l10n.statisticsTotal));
      expect(find.byType(DocumentsPage), findsOneWidget);
    });

    testWidgets('the inbox opens the documents with its tag', (tester) async {
      await pump(tester);
      await tap(tester, find.text(_l10n.statisticsInbox));
      expect(find.byType(DocumentsPage), findsOneWidget);
      expect(router.state.uri.queryParameters['tag'], '5');
    });
  });

  testWidgets('pulling down refreshes everything', (tester) async {
    await pump(tester);
    await tester.fling(
      find
          .descendant(
            of: find.byType(DashboardPage),
            matching: find.byType(Scrollable),
          )
          .first,
      const Offset(0, 500),
      1000,
    );
    await tester.pumpAndSettle();
    expect(views.single.refreshes, [false]);
    expect(statistics.single.refreshes, 1);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DashboardPage)),
    );
    final unpaid = container.read(
      documentsNotifierProvider(const DocumentsQuery('a', viewId: 9)).notifier,
    ) as FakeDocuments;
    expect(unpaid.refreshes, [false]);
  });

  testWidgets('choosing it in the menu refreshes quietly', (tester) async {
    await pump(tester);
    await tap(
      tester,
      find.descendant(
        of: find.byType(SidePanel),
        matching: find.text(_l10n.menuDashboard),
      ),
    );
    expect(views.single.refreshes, [true]);
    expect(statistics.single.refreshes, 1);
  });

  testWidgets('touching and holding a document lists what it is related to', (
    tester,
  ) async {
    await pump(tester);
    final bill = inSection('Unpaid', find.text('Electricity bill'));
    await tester.longPress(bill);
    await tester.pumpAndSettle();
    expect(
      find.text(_l10n.relatedDocuments('Electricity bill')),
      findsOneWidget,
    );
    expect(
      find.text(_l10n.documentsOfCorrespondent('Northwind Energy')),
      findsOneWidget,
    );
    await tap(tester, find.text(_l10n.documentsWithTag('Health')));
    expect(find.byType(DocumentsPage), findsOneWidget);
    expect(router.state.uri.queryParameters['tag'], '6');
  });

  testWidgets('works in a narrow window', (tester) async {
    await pump(tester, size: phone);
    expect(find.byType(SidePanel), findsNothing);
    expect(find.byTooltip(_l10n.showMenu), findsOneWidget);
    expect(find.text('Unpaid'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testLayouts(
    () => const DashboardPage(accountId: 'a'),
    overrides: () => [
      ...savedViewsOverrides(views: (_) => _state),
      statisticsOverride(),
      documentsOverride(),
      ...namesOverrides(),
      fieldNamesOverride(),
      viewsOverride(),
      thumbnailProvider.overrideWith((ref, key) => const Stream.empty()),
    ],
    content: {
      ...fakeDocumentText,
      'Unpaid',
      'Taxes',
      'Bills',
      'Nov 24, 2026 · Northwind Energy',
      'Oct 5, 2026',
      '1,204',
      '12',
      '3',
      '42',
      '98,765',
    },
  );
}
