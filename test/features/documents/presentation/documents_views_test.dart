import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_views.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

const _sizes = [
  Size(320, 568),
  Size(568, 320),
  phone,
  Size(915, 412),
  uprightTablet,
  tablet,
];

String _name(DocumentsView view) => switch (view) {
  DocumentsView.list => _l10n.documentsViewList,
  DocumentsView.compact => _l10n.documentsViewCompact,
  DocumentsView.thumbnails => _l10n.documentsViewThumbnails,
};

Finder _button(DocumentsView view) =>
    find.byTooltip(_l10n.documentsViewButton(_name(view)));

void main() {
  late int thumbnails;
  late int lists;
  late int names;

  setUp(() => thumbnails = lists = names = 0);

  List<Override> overrides(FakeViews? views) => [
    accountsNotifierProvider.overrideWith(
      () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
    ),
    viewsOverride(views),
    documentsOverride(() {
      lists++;
      return fakeDocuments;
    }),
    correspondentNamesProvider.overrideWith((ref, id) async {
      names++;
      return fakeCorrespondents;
    }),
    documentTagsProvider.overrideWith((ref, id) async {
      names++;
      return fakeTags;
    }),
    thumbnailProvider.overrideWith((ref, key) {
      thumbnails++;
      return const Stream.empty();
    }),
  ];

  Future<void> pump(
    WidgetTester tester, {
    Size size = phone,
    FakeViews? views,
    bool settle = true,
  }) {
    tester.setWindow(size);
    return tester.pumpApp(
      const DocumentsPage(accountId: 'a'),
      overrides: overrides(views),
      settle: settle,
    );
  }

  Future<void> choose(
    WidgetTester tester,
    DocumentsView from,
    DocumentsView to,
  ) async {
    await tester.tap(_button(from));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_name(to)));
    await tester.pumpAndSettle();
  }

  Future<void> turn(WidgetTester tester, Size size) async {
    tester.setWindow(size);
    await tester.pumpAndSettle();
  }

  void expectView(DocumentsView view) {
    expect(_button(view), findsOneWidget);
    expect(find.text('Electricity bill'), findsOneWidget);
    expect(find.text('Nov 24, 2026'), findsOneWidget);
    switch (view) {
      case DocumentsView.list:
        expect(find.byType(Thumbnail), findsNothing);
        expect(find.byType(GridView), findsNothing);
        expect(find.text('Northwind Energy'), findsOneWidget);
        expect(find.text('Tax'), findsOneWidget);
      case DocumentsView.compact:
        expect(find.byType(Thumbnail), findsWidgets);
        expect(find.byType(GridView), findsNothing);
        expect(find.text('Northwind Energy'), findsNothing);
      case DocumentsView.thumbnails:
        expect(find.byType(Thumbnail), findsWidgets);
        expect(find.byType(GridView), findsOneWidget);
        expect(find.text('Northwind Energy'), findsNothing);
    }
  }

  for (final size in _sizes) {
    testWidgets('the width decides at first, $size', (tester) async {
      await pump(tester, size: size);
      expectView(DocumentsView.standard(wide: size.width >= 600));
    });

    for (final view in DocumentsView.values) {
      testWidgets('${view.name} can be used, $size', (tester) async {
        await pump(tester, size: size, views: FakeViews.both(view));
        expectView(view);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final view in DocumentsView.values) {
    // Some scripts have higher lines, which the fonts of tests do not.
    testWidgets('lines are as high in every script, ${view.name}', (
      tester,
    ) async {
      await pump(tester, views: FakeViews.both(view));
      for (final text in [
        'Electricity bill',
        'Nov 24, 2026',
        if (view == DocumentsView.list) ...['Northwind Energy', 'Tax'],
      ]) {
        final widget = tester.widget<Text>(find.text(text));
        expect(widget.strutStyle?.forceStrutHeight, isTrue, reason: text);
        expect(
          tester.getSize(find.text(text)).height,
          closeTo(widget.style!.fontSize! * widget.style!.height!, 0.5),
          reason: text,
        );
      }
    });
  }

  testWidgets('each view can be chosen from each', (tester) async {
    await pump(tester);
    var current = DocumentsView.compact;
    for (final next in [
      DocumentsView.list,
      DocumentsView.thumbnails,
      DocumentsView.compact,
      DocumentsView.thumbnails,
      DocumentsView.list,
      DocumentsView.compact,
    ]) {
      await choose(tester, current, next);
      expectView(next);
      current = next;
    }
    expect(lists, 1);
    expect(names, 2);
  });

  testWidgets('the choice marks the current view', (tester) async {
    await pump(tester);
    await tester.tap(_button(DocumentsView.compact));
    await tester.pumpAndSettle();
    final items = tester.widgetList<CheckedPopupMenuItem<DocumentsView>>(
      find.byType(CheckedPopupMenuItem<DocumentsView>),
    );
    expect([for (final item in items) item.value], DocumentsView.values);
    expect([for (final item in items) item.checked], [false, true, false]);
  });

  testWidgets('each orientation has its own', (tester) async {
    const onItsSide = Size(915, 412);
    await pump(tester);
    await choose(tester, DocumentsView.compact, DocumentsView.list);
    await turn(tester, onItsSide);
    expectView(DocumentsView.thumbnails);
    await choose(tester, DocumentsView.thumbnails, DocumentsView.compact);
    await turn(tester, phone);
    expectView(DocumentsView.list);
    await turn(tester, onItsSide);
    expectView(DocumentsView.compact);
    expect(lists, 1);
    expect(names, 2);
  });

  testWidgets('a list downloads no thumbnails', (tester) async {
    await pump(tester, views: FakeViews.both(DocumentsView.list));
    expect(thumbnails, 0);
    await choose(tester, DocumentsView.list, DocumentsView.compact);
    expect(thumbnails, greaterThan(0));
  });

  testWidgets('a view holds that cannot be saved, and the app says so', (
    tester,
  ) async {
    await pump(tester, views: FakeViews()..error = Exception('private'));
    await choose(tester, DocumentsView.compact, DocumentsView.list);
    expectView(DocumentsView.list);
    expect(find.text(_l10n.settingNotSaved), findsOneWidget);
  });

  testWidgets('waits for the stored choice, without thumbnails', (
    tester,
  ) async {
    final stored = Completer<ChosenViews>();
    final views = FakeViews(stored.future);
    await pump(tester, views: views, settle: false);
    await tester.pump();
    expect(find.bySemanticsLabel(_l10n.loading), findsOneWidget);
    stored.complete(const ChosenViews(portrait: DocumentsView.list));
    await tester.pumpAndSettle();
    expectView(DocumentsView.list);
    expect(thumbnails, 0);
  });

  testWidgets('a choice that cannot be read is none', (tester) async {
    await pump(tester, views: FakeViews()..loadError = StateError('closed'));
    expectView(DocumentsView.compact);
  });

  for (final view in DocumentsView.values) {
    group('${view.name},', () {
      testLayouts(
        () => const DocumentsPage(accountId: 'a'),
        overrides: () => overrides(FakeViews.both(view)),
        content: fakeDocumentText,
      );
    });
  }

  group('the choice,', () {
    testLayouts(
      () => const DocumentsPage(accountId: 'a'),
      overrides: () => overrides(FakeViews.both(DocumentsView.list)),
      content: fakeDocumentText,
      open: (tester) async {
        await tester.tap(find.byType(PopupMenuButton<DocumentsView>));
        await tester.pumpAndSettle();
        expect(
          find.byType(CheckedPopupMenuItem<DocumentsView>),
          findsNWidgets(3),
        );
      },
    );
  });
}
