import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/document_items.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/view_page.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_documents.dart';
import '../../../support/fake_lock.dart';
import '../../../support/fake_saved_views.dart';
import '../../../support/pump_home.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

const _long = 'Everything about the house, the garden and the garage';

/// Saved views chosen in the main menu, in the whole app.
void main() {
  late GoRouter router;
  late FakeLock lock;
  late List<FakeSavedViews> views;

  Future<void> pump(WidgetTester tester, Size size) async {
    views = [];
    (:lock, :router, start: _) = await tester.pumpHome(
      size,
      savedViews: savedViewsOverrides(created: views.add),
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<bool> back(WidgetTester tester) async {
    final handled = await router.routerDelegate.popRoute();
    await tester.pumpAndSettle();
    return handled;
  }

  Finder inMenu(String text) =>
      find.descendant(of: find.byType(SidePanel), matching: find.text(text));

  Finder inBar(Finder finder) =>
      find.descendant(of: find.byType(AppBar), matching: finder);

  /// The documents of the view with [id], as the fake has them.
  FakeDocuments documentsOf(WidgetTester tester, int id) =>
      ProviderScope.containerOf(tester.element(find.byType(ViewPage))).read(
        documentsNotifierProvider(DocumentsQuery('a', viewId: id)).notifier,
      ) as FakeDocuments;

  testWidgets('in a narrow window, a view closes the menu and is shown', (
    tester,
  ) async {
    await pump(tester, phone);
    await tap(tester, find.byTooltip(_l10n.showMenu));
    await tap(tester, inMenu('Unpaid'));

    expect(find.byType(SidePanel), findsNothing);
    expect(find.byType(ViewPage), findsOneWidget);
    expect(inBar(find.text('Unpaid')), findsOneWidget);
    expect(inBar(find.byIcon(Icons.inbox_outlined)), findsOneWidget);
    expect(find.text('Electricity bill'), findsOneWidget);
    expect(router.state.uri.path, '/accounts/a/views/9');
  });

  testWidgets('in a wide window, the menu stays and marks the view', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, tablet);
    await tap(tester, inMenu('Bills'));
    expect(find.byType(ViewPage), findsOneWidget);
    expect(find.byType(SidePanel), findsOneWidget);
    expect(
      tester.getSemantics(inMenu('Bills')),
      isSemantics(
        label: _l10n.savedViewWithCount('Bills', 12),
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(inMenu(_l10n.menuDocuments)),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('back returns to the page before it', (tester) async {
    await pump(tester, tablet);
    await tap(tester, inMenu('Bills'));
    expect(await back(tester), isTrue);
    expect(find.byType(DocumentsPage), findsOneWidget);
    expect(find.byType(ViewPage), findsNothing);
  });

  testWidgets('a document opens, and back returns to the view', (tester) async {
    await pump(tester, tablet);
    await tap(tester, inMenu('Bills'));
    await tap(tester, find.text('Electricity bill'));
    expect(find.byType(DocumentPage), findsOneWidget);
    expect(router.state.uri.path, '/accounts/a/views/4/documents/7');
    expect(await back(tester), isTrue);
    expect(find.byType(ViewPage), findsOneWidget);
  });

  testWidgets('each view has its display mode', (tester) async {
    await pump(tester, tablet);
    await tap(tester, inMenu(_long));
    expect(find.byType(DocumentRow), findsWidgets);
    expect(find.byType(DocumentCompactRow), findsNothing);

    await tap(tester, inMenu('Bills'));
    expect(find.byType(DocumentCompactRow), findsWidgets);
    expect(find.byType(DocumentRow), findsNothing);
  });

  testWidgets('choosing the view again asks the server quietly', (
    tester,
  ) async {
    await pump(tester, tablet);
    await tap(tester, inMenu('Bills'));
    expect(documentsOf(tester, 4).refreshes, isEmpty);
    await tap(tester, inMenu('Bills'));
    expect(documentsOf(tester, 4).refreshes, [true]);
  });

  testWidgets('the views are asked for at the start, also when the menu is '
      'closed', (tester) async {
    await pump(tester, phone);
    expect(find.byType(SidePanel), findsNothing);
    expect(views.map((notifier) => notifier.accountId), ['a']);
  });

  testWidgets('coming back to the app asks for the views quietly', (
    tester,
  ) async {
    await pump(tester, phone);
    await resume(tester);
    expect(views.single.refreshes, [true]);
  });

  testWidgets('coming back to a locked app asks after the unlock', (
    tester,
  ) async {
    await pump(tester, phone);
    final lockedAtRefresh = <bool>[];
    views.single.onRefresh = () => lockedAtRefresh.add(lock.state.locked);
    lock.become(
      const AppLockState(
        loaded: true,
        period: LockPeriod.onStartup,
        locked: true,
      ),
    );
    // The lock asks for the fingerprint, which the fake gives at once.
    await resume(tester);
    expect(lock.state.locked, isFalse);
    expect(lockedAtRefresh, [false]);
  });
}

Future<void> resume(WidgetTester tester) async {
  tester.binding
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
    ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
    ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}
