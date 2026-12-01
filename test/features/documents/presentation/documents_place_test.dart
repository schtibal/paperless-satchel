import 'dart:async';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_views.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

/// Keeping the place in the browser.
void main() {
  // Of different heights in a list.
  final documents = [
    for (var i = 0; i < 50; i++)
      DocumentSummary(
        id: i,
        title: 'Document $i',
        created: DateTime(2026),
        modified: DateTime.utc(2026),
        correspondentId: i.isEven ? 3 : null,
        tagIds: i % 3 == 0 ? const [5] : const [],
      ),
  ];

  late FakeViews views;

  Future<void> pump(
    WidgetTester tester,
    DocumentsView view, {
    Size size = phone,
    FutureOr<Map<int, String>> Function()? correspondents,
  }) {
    views = FakeViews.both(view);
    tester.setWindow(size);
    return tester.pumpApp(
      const DocumentsPage(accountId: 'a'),
      overrides: [
        accountsNotifierProvider.overrideWith(
          () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
        ),
        viewsOverride(views),
        documentsOverride(() => documents),
        correspondentNamesProvider.overrideWith(
          (ref, id) async => (correspondents ?? () => fakeCorrespondents)(),
        ),
        documentTagsProvider.overrideWith((ref, id) async => fakeTags),
      ],
    );
  }

  Future<void> show(
    WidgetTester tester,
    DocumentsView view, {
    bool landscape = false,
  }) async {
    unawaited(views.choose(view, landscape: landscape));
    await tester.pumpAndSettle();
  }

  Finder scrollable(WidgetTester tester) =>
      find.byType(GridView).evaluate().isEmpty
      ? find.byType(ListView)
      : find.byType(GridView);

  /// The documents that can be seen, at least in part.
  List<int> visible(WidgetTester tester) {
    final window = tester.getRect(scrollable(tester));
    return [
      for (var i = 0; i < documents.length; i++)
        if (find.text('Document $i').evaluate().isNotEmpty)
          if (tester.getRect(find.text('Document $i')) case final rect
              when rect.bottom > window.top && rect.top < window.bottom)
            i,
    ];
  }

  Future<void> scroll(WidgetTester tester, double distance) async {
    await tester.drag(scrollable(tester), Offset(0, -distance));
    await tester.pumpAndSettle();
  }

  for (final from in DocumentsView.values) {
    for (final to in DocumentsView.values) {
      if (from == to) continue;
      for (final size in [phone, tablet, const Size(915, 412)]) {
        testWidgets('${from.name} to ${to.name}, $size', (tester) async {
          await pump(tester, from, size: size);
          await scroll(tester, 700);
          final top = visible(tester).first;
          expect(top, greaterThan(0));
          await show(tester, to, landscape: size.width > size.height);
          // The title of the first can be above the top, in a grid.
          expect(visible(tester).take(8), contains(top));
          await show(tester, from, landscape: size.width > size.height);
          expect(visible(tester), contains(top));
        });
      }
    }
  }

  testWidgets('the end stays the end, without moving on its own', (
    tester,
  ) async {
    await pump(tester, DocumentsView.thumbnails);
    await scroll(tester, 20000);
    expect(visible(tester), contains(49));
    final top = visible(tester).first;
    await show(tester, DocumentsView.list);
    expect(visible(tester), containsAll([top, 49]));
    // Not shorter than the window.
    expect(
      tester.getRect(find.text('Document 49')).bottom,
      greaterThan(phone.height - 80),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
    await show(tester, DocumentsView.thumbnails);
    expect(visible(tester), contains(top));
  });

  testWidgets('the whole of a first document is shown after a change', (
    tester,
  ) async {
    await pump(tester, DocumentsView.compact);
    await scroll(tester, 70);
    expect(tester.getTopLeft(find.text('Document 0')).dy, lessThan(56));
    await show(tester, DocumentsView.list);
    expect(
      tester.getTopLeft(find.text('Document 0')).dy,
      greaterThanOrEqualTo(56),
    );
  });

  testWidgets('a list at its top stays there', (tester) async {
    await pump(tester, DocumentsView.compact);
    for (final view in [
      DocumentsView.thumbnails,
      DocumentsView.list,
      DocumentsView.compact,
    ]) {
      await show(tester, view);
      expect(visible(tester).first, 0);
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        0,
      );
    }
  });

  testWidgets('turning the device keeps the place in a grid', (tester) async {
    await pump(tester, DocumentsView.thumbnails);
    await scroll(tester, 1500);
    final top = visible(tester).first;
    tester.setWindow(tablet);
    await tester.pumpAndSettle();
    expect(visible(tester).take(8), contains(top));
  });

  testWidgets('turning the device keeps the place when the view differs', (
    tester,
  ) async {
    await pump(tester, DocumentsView.compact);
    await show(tester, DocumentsView.thumbnails, landscape: true);
    await scroll(tester, 1500);
    final top = visible(tester).first;
    tester.setWindow(tablet);
    await tester.pumpAndSettle();
    expect(find.byType(GridView), findsOneWidget);
    expect(visible(tester).take(8), contains(top));
  });

  testWidgets('names that turn out to be hidden do not move the list', (
    tester,
  ) async {
    final names = Completer<Map<int, String>>();
    await pump(tester, DocumentsView.list, correspondents: () => names.future);
    await scroll(tester, 1000);
    final top = visible(tester).first;
    final before = tester.getTopLeft(find.text('Document $top')).dy;
    names.complete(const {});
    await tester.pumpAndSettle();
    // Its own row can become lower by a line.
    expect(
      tester.getTopLeft(find.text('Document $top')).dy,
      closeTo(before, 20),
    );
  });

  testWidgets('a tap on the status bar of iOS scrolls to the top', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 40);
    await pump(tester, DocumentsView.compact);
    await scroll(tester, 1500);
    expect(visible(tester).first, greaterThan(0));
    // As iOS does.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.statusBar.name,
      SystemChannels.statusBar.codec.encodeMethodCall(
        const MethodCall('handleScrollToTop'),
      ),
      null,
    );
    await tester.pumpAndSettle();
    expect(visible(tester).first, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
