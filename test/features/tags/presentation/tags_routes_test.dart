import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/dashboard/presentation/dashboard_page.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/filter_line.dart';
import 'package:paperless_satchel/features/home/presentation/home_page.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/tags/domain/tags_mode.dart';
import 'package:paperless_satchel/features/tags/presentation/tag_cloud.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_search.dart';
import '../../../support/fake_tags.dart';
import '../../../support/fake_tags_server.dart';
import '../../../support/pump_home.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// From the menu to the documents of a tag, and back.
void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<Home> openPage(
    WidgetTester tester,
    Size size, {
    FakeAllTags? tags,
    TagsMode mode = TagsMode.list,
  }) async {
    final home = await tester.pumpHome(
      size,
      tags: tags ?? FakeAllTags(tagsState()),
      tagsMode: FakeTagsMode(mode),
    );
    if (size == phone) await tap(tester, find.byTooltip(_l10n.showMenu));
    await tap(tester, find.text(_l10n.menuTags));
    return home;
  }

  String path(Home home) =>
      home.router.routerDelegate.currentConfiguration.uri.path;

  for (final size in [phone, tablet]) {
    testWidgets('the menu leads to the page at $size', (tester) async {
      final home = await openPage(tester, size);
      expect(find.byType(TagsPage), findsOneWidget);
      expect(find.text(_l10n.notAvailableYet), findsNothing);
      expect(path(home), '/accounts/a/tags');
      expect(
        tester.widget<HomePage>(find.byType(HomePage)).selected,
        MenuEntry.tags,
      );
      await back(tester);
      expect(find.byType(TagsPage), findsNothing);
      expect(find.byType(DocumentsPage), findsOneWidget);
    });

    for (final mode in TagsMode.values) {
      testWidgets('the ${mode.name} leads to documents at $size', (
        tester,
      ) async {
        final home = await openPage(tester, size, mode: mode);
        await tap(
          tester,
          mode == TagsMode.list
              ? find.byTooltip(_l10n.tagDocuments('Tax'))
              : find.text('Tax'),
        );
        final page = tester.widget<DocumentsPage>(find.byType(DocumentsPage));
        expect(page.tagId, 5);
        expect(page.correspondentId, isNull);
        expect(path(home), '/accounts/a/tags/5');
        expect(
          find.descendant(
            of: find.byType(FilterLine),
            matching: find.text(_l10n.filteredByTag('Tax')),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<HomePage>(find.byType(HomePage)).selected,
          MenuEntry.tags,
        );

        await tap(tester, find.byTooltip('Back'));
        expect(path(home), '/accounts/a/tags');
        expect(
          find.byType(TagCloud),
          mode == TagsMode.cloud ? findsOneWidget : findsNothing,
        );
      });
    }

    for (final button in [true, false]) {
      testWidgets('back keeps the place, search and order at $size, '
          '${button ? 'button' : 'system'}', (tester) async {
        final all = manyTags(300);
        final tags = FakeAllTags(tagsState(items: all));
        await openPage(tester, size, tags: tags);
        await tap(tester, find.byTooltip(_l10n.sort));
        await tap(tester, find.text(_l10n.sortDescending));
        final box = find.descendant(
          of: find.byType(TagsPage),
          matching: find.byType(TextField),
        );
        await tester.enterText(box, 'ag 01');
        await tester.pumpAndSettle();
        await tester.drag(
          find.descendant(
            of: find.byType(TagsPage),
            matching: find.byType(ListView),
          ),
          const Offset(0, -1500),
        );
        await tester.pumpAndSettle();
        final name = all
            .map((tag) => tag.name)
            .firstWhere(
              (name) =>
                  find.text(name).evaluate().isNotEmpty &&
                  tester.getRect(find.text(name)).top > 250 &&
                  tester.getRect(find.text(name)).bottom < 500,
            );
        final before = tester.getTopLeft(find.text(name));
        final retries = tags.retries;
        await tap(tester, find.byTooltip(_l10n.tagDocuments(name)));
        expect(find.byType(TagsPage), findsNothing);
        if (button) {
          await tap(tester, find.byTooltip('Back'));
        } else {
          await back(tester);
        }
        expect(find.byType(TagsPage), findsOneWidget);
        expect(tester.getTopLeft(find.text(name)), before);
        final field = tester.widget<TextField>(box);
        expect(field.controller!.text, 'ag 01');
        // It must not bring the keyboard.
        expect(field.focusNode!.hasFocus, isFalse);
        expect(tags.retries, retries);
      });
    }

    testWidgets('a document closes to the documents at $size', (tester) async {
      final home = await openPage(tester, size);
      await tap(tester, find.byTooltip(_l10n.tagDocuments('Tax')));
      for (final close in [
        () => tap(tester, find.byTooltip(_l10n.closeDocument)),
        () => back(tester),
      ]) {
        await tap(tester, find.text('Electricity bill'));
        expect(path(home), '/accounts/a/tags/5/documents/7');
        await close();
        expect(find.byType(DocumentPage), findsNothing);
        expect(path(home), '/accounts/a/tags/5');
      }
    });

    testWidgets('removing the filter leads to all documents at $size', (
      tester,
    ) async {
      final home = await openPage(tester, size);
      await tap(tester, find.byTooltip(_l10n.tagDocuments('Tax')));
      await tap(tester, find.byTooltip(_l10n.removeFilter));
      expect(path(home), '/accounts/a');
      expect(find.byType(FilterLine), findsNothing);
    });
  }

  testWidgets('an address that is not one leads to the page', (tester) async {
    final home = await tester.pumpHome(tablet);
    home.router.go('/accounts/a/tags/x');
    await tester.pumpAndSettle();
    expect(find.byType(TagsPage), findsOneWidget);
    home.router.go('/accounts/a/tags/5/documents/x');
    await tester.pumpAndSettle();
    expect(tester.widget<DocumentsPage>(find.byType(DocumentsPage)).tagId, 5);
  });

  testWidgets('another account starts at its dashboard', (tester) async {
    final home = await openPage(tester, phone);
    await tap(tester, find.byTooltip(_l10n.sort));
    home.start.become(LoggedIn(fakeAccount('b')));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.sortAscending), findsNothing);
    expect(find.byType(TagsPage), findsNothing);
    expect(
      tester.widget<DashboardPage>(find.byType(DashboardPage)).accountId,
      'b',
    );
  });
}
