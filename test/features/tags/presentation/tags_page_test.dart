import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/domain/tags_mode.dart';
import 'package:paperless_satchel/features/tags/presentation/tag_cloud.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

import '../../../support/fake_search.dart';
import '../../../support/fake_tags.dart';
import '../../../support/fake_tags_server.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

void main() {
  final opened = <int>[];
  TagsPage page() => TagsPage(accountId: 'a', onOpen: opened.add);

  setUp(opened.clear);

  Future<void> pump(
    WidgetTester tester, {
    FakeAllTags? tags,
    FakeTagsMode? mode,
    Size size = phone,
    bool settle = true,
  }) async {
    // The overrides of a page that is there already would stay.
    await tester.pumpWidget(const SizedBox());
    tester.setWindow(size);
    await tester.pumpApp(
      page(),
      overrides: tagsOverrides(tags: tags, mode: mode),
      settle: settle,
    );
    if (!settle) {
      await tester.pump();
      await tester.pump();
    }
  }

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  Future<void> sort(WidgetTester tester, String text) async {
    await tester.tap(find.byTooltip(_l10n.sort));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// The names that are in the list, from the top.
  List<String> shown(WidgetTester tester, [List<DocumentTag>? tags]) {
    final names = [
      for (final tag in tags ?? fakeTagList)
        if (find.text(tag.name).evaluate().isNotEmpty) tag.name,
    ];
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    return names..sort((a, b) => top(a).compareTo(top(b)));
  }

  final long = fakeTagList[2].name;

  for (final size in [phone, tablet]) {
    testWidgets('lists all tags by name at $size', (tester) async {
      await pump(tester, size: size);
      expect(find.text(_l10n.menuTags), findsOneWidget);
      expect(shown(tester), ['empty', 'Health', 'old', 'Tax', long]);
      expect(find.text('1,200 documents'), findsOneWidget);
      expect(find.text('1 document'), findsOneWidget);
      expect(find.text('0 documents'), findsOneWidget);
      // The number of one is not known.
      expect(find.textContaining('document'), findsNWidgets(4));
    });

    testWidgets('has a search box and no filter icon at $size', (tester) async {
      await pump(tester, size: size);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byTooltip(_l10n.filter), findsNothing);
      expect(find.byTooltip(_l10n.showTagCloud), findsOneWidget);
    });
  }

  testWidgets('shows colors', (tester) async {
    await pump(tester);
    final colors = {
      for (final box in tester.widgetList<DecoratedBox>(
        find.byType(DecoratedBox),
      ))
        if (box.decoration case BoxDecoration(:final color?)) color,
    };
    expect(
      colors,
      containsAll(const [
        Color(0xFFE31A1C),
        Color(0xFFFFFF99),
        Color(0xFF1F78B4),
      ]),
    );
  });

  testWidgets('offers the menu when it is hidden', (tester) async {
    await pump(tester);
    expect(find.byType(ShowMenuButton), findsOneWidget);
    await pump(tester, size: tablet);
    expect(find.byType(ShowMenuButton), findsNothing);
  });

  testWidgets('the icon shows the documents of its tag', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip(_l10n.tagDocuments('Tax')));
    expect(opened, [5]);
  });

  testWidgets('a tag is read out as a whole', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(
      tester.getSemantics(find.text('Tax')).label,
      contains('1,200 documents'),
    );
    semantics.dispose();
  });

  group('on opening,', () {
    testWidgets('a list that is on the way is not requested again', (
      tester,
    ) async {
      final tags = FakeAllTags(tagsState(loading: true));
      await pump(tester, tags: tags, settle: false);
      expect(tags.retries, 0);
    });

    testWidgets('a list that the search has already is requested again, once', (
      tester,
    ) async {
      final tags = FakeAllTags(tagsState());
      await pump(tester, tags: tags);
      await search(tester, 'a');
      expect(tags.retries, 1);
    });
  });

  group('searching', () {
    for (final (text, found) in [
      ('e', ['empty', 'Health', long]),
      ('ax', ['Tax']),
      ('TAX', ['Tax']),
      ('uberw', [long]),
      (' l', ['Health', 'old', long]),
    ]) {
      testWidgets('"$text" shows $found', (tester) async {
        await pump(tester);
        await search(tester, text);
        // An entry of the search box itself is no tag.
        expect(
          [
            for (final name in shown(tester))
              if (name != text) name,
          ],
          [
            for (final name in found)
              if (name != text) name,
          ],
        );
      });
    }

    testWidgets('each character counts, and clearing shows all', (
      tester,
    ) async {
      await pump(tester);
      await search(tester, 'h');
      expect(shown(tester), ['Health', long]);
      await search(tester, 'he');
      expect(shown(tester), ['Health']);
      await tester.tap(find.byTooltip(_l10n.clearSearch));
      await tester.pumpAndSettle();
      expect(shown(tester), hasLength(5));
    });

    testWidgets('shows those that arrive if they match', (tester) async {
      final tags = FakeAllTags(tagsState());
      await pump(tester, tags: tags);
      await search(tester, 'ta');
      expect(shown(tester), ['Tax']);
      const more = [
        DocumentTag(id: 20, name: 'mytag', documentCount: 2),
        DocumentTag(id: 21, name: 'other', documentCount: 2),
      ];
      tags.become(tagsState(items: [...fakeTagList, ...more]));
      await tester.pumpAndSettle();
      expect(shown(tester, [...fakeTagList, ...more]), ['mytag', 'Tax']);
    });

    testWidgets('says that none match', (tester) async {
      await pump(tester);
      await search(tester, 'zzz');
      expect(find.text(_l10n.noTagsMatch), findsOneWidget);
      expect(find.text(_l10n.noTags), findsNothing);
    });

    testWidgets('does not say so while more is coming', (tester) async {
      await pump(
        tester,
        tags: FakeAllTags(tagsState(loading: true)),
        settle: false,
      );
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump();
      expect(find.text(_l10n.noTagsMatch), findsNothing);
      expect(find.bySemanticsLabel(_l10n.loading), findsOneWidget);
    });

    testWidgets('starts at the top', (tester) async {
      await pump(tester, tags: FakeAllTags(tagsState(items: manyTags(300))));
      await tester.drag(find.byType(ListView), const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(find.text('Tag 0001'), findsNothing);
      await search(tester, 'tag');
      expect(find.text('Tag 0001'), findsOneWidget);
    });
  });

  testWidgets('moving the cursor in the search keeps the place', (
    tester,
  ) async {
    await pump(tester, tags: FakeAllTags(tagsState(items: manyTags(300))));
    await search(tester, 'tag');
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('Tag 0001'), findsNothing);
    final field = tester.widget<TextField>(find.byType(TextField));
    field.controller!.selection = const TextSelection.collapsed(offset: 1);
    await tester.pumpAndSettle();
    expect(find.text('Tag 0001'), findsNothing);
  });

  testWidgets('the empty search box says what it searches', (tester) async {
    await pump(tester);
    expect(find.text(_l10n.searchTags), findsOneWidget);
  });

  testWidgets('does not say that some are missing while they are loading', (
    tester,
  ) async {
    await pump(
      tester,
      tags: FakeAllTags(tagsState(loading: true, complete: false)),
      settle: false,
    );
    expect(find.text('Tax'), findsOneWidget);
    expect(find.text(_l10n.tagsIncomplete), findsNothing);
  });

  group('sorting', () {
    testWidgets('by name, descending', (tester) async {
      await pump(tester);
      await sort(tester, _l10n.sortDescending);
      expect(shown(tester), [long, 'Tax', 'old', 'Health', 'empty']);
    });

    testWidgets('by documents, in both directions', (tester) async {
      await pump(tester);
      await sort(tester, _l10n.sortDocumentCount);
      expect(shown(tester), ['empty', 'Health', long, 'Tax', 'old']);
      await sort(tester, _l10n.sortDescending);
      expect(shown(tester), ['Tax', long, 'Health', 'empty', 'old']);
    });

    testWidgets('offers no date', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip(_l10n.sort));
      await tester.pumpAndSettle();
      expect(find.text(_l10n.sortName), findsOneWidget);
      expect(find.text(_l10n.sortLastDocument), findsNothing);
    });

    testWidgets('keeps the search', (tester) async {
      await pump(tester);
      await search(tester, 'h');
      await sort(tester, _l10n.sortDescending);
      expect(shown(tester), [long, 'Health']);
    });
  });

  testWidgets('keeps its place when others arrive and go', (tester) async {
    final all = manyTags(300);
    final tags = FakeAllTags(
      tagsState(items: [...all.where((tag) => tag.id.isEven)]),
    );
    await pump(tester, tags: tags);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final seen = all.firstWhere((tag) {
      final text = find.text(tag.name);
      if (text.evaluate().isEmpty) return false;
      return tester.getTopLeft(text).dy >
          tester.getTopLeft(find.byType(ListView)).dy;
    });
    final before = tester.getTopLeft(find.text(seen.name));
    for (final items in [all, all.where((tag) => tag.id % 4 == seen.id % 4)]) {
      tags.become(tagsState(items: [...items]));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text(seen.name)), before);
    }
  });

  testWidgets('shows what has changed', (tester) async {
    final tags = FakeAllTags(tagsState(loading: true));
    await pump(tester, tags: tags, settle: false);
    tags.become(
      tagsState(
        items: const [DocumentTag(id: 5, name: 'Taxes', documentCount: 7)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Taxes'), findsOneWidget);
    expect(find.text('7 documents'), findsOneWidget);
    expect(find.text('Tax'), findsNothing);
    expect(find.text('Health'), findsNothing);
  });

  group('the toggle', () {
    testWidgets('shows the cloud, and the list again', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip(_l10n.showTagCloud));
      await tester.pumpAndSettle();
      expect(find.byType(TagCloud), findsOneWidget);
      expect(find.byType(ListView), findsNothing);
      expect(shown(tester), hasLength(5));

      await tester.tap(find.byTooltip(_l10n.showTagList));
      await tester.pumpAndSettle();
      expect(find.byType(TagCloud), findsNothing);
      expect(find.text('1,200 documents'), findsOneWidget);
    });

    testWidgets('is as it was left', (tester) async {
      await pump(tester, mode: FakeTagsMode(TagsMode.cloud));
      expect(find.byType(TagCloud), findsOneWidget);
    });

    testWidgets('shows neither until that is known', (tester) async {
      final known = Completer<TagsMode>();
      await pump(tester, mode: FakeTagsMode(known.future), settle: false);
      expect(find.byType(TagCloud), findsNothing);
      expect(find.text('Tax'), findsNothing);
      known.complete(TagsMode.cloud);
      await tester.pumpAndSettle();
      expect(find.byType(TagCloud), findsOneWidget);
    });

    testWidgets('says if the choice could not be saved', (tester) async {
      await pump(tester, mode: FakeTagsMode()..error = Exception('private'));
      await tester.tap(find.byTooltip(_l10n.showTagCloud));
      await tester.pumpAndSettle();
      expect(find.text(_l10n.settingNotSaved), findsOneWidget);
      expect(find.byType(TagCloud), findsOneWidget);
    });
  });

  group('in the cloud,', () {
    Future<void> pumpCloud(WidgetTester tester, [FakeAllTags? tags]) =>
        pump(tester, tags: tags, mode: FakeTagsMode(TagsMode.cloud));

    testWidgets('the search box is there, but disabled', (tester) async {
      await pumpCloud(tester);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    });

    testWidgets('sorting is disabled', (tester) async {
      await pumpCloud(tester);
      await tester.tap(find.byTooltip(_l10n.sort), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text(_l10n.sortAscending), findsNothing);
    });

    testWidgets('all are shown, and the list keeps its search', (tester) async {
      await pump(tester);
      await search(tester, 'h');
      await tester.tap(find.byTooltip(_l10n.showTagCloud));
      await tester.pumpAndSettle();
      expect(shown(tester), hasLength(5));
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'h',
      );
      expect(find.byTooltip(_l10n.clearSearch), findsNothing);
      await tester.tap(find.byTooltip(_l10n.showTagList));
      await tester.pumpAndSettle();
      expect(shown(tester), ['Health', long]);
    });

    testWidgets('tags are by name, whatever the order of the list', (
      tester,
    ) async {
      const pair = [
        DocumentTag(id: 1, name: 'aa', documentCount: 1),
        DocumentTag(id: 2, name: 'bb', documentCount: 9),
      ];
      await pump(tester, tags: FakeAllTags(tagsState(items: pair)));
      await sort(tester, _l10n.sortDescending);
      expect(shown(tester, pair), ['bb', 'aa']);
      await tester.tap(find.byTooltip(_l10n.showTagCloud));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.text('aa')).dx,
        lessThan(tester.getCenter(find.text('bb')).dx),
      );
    });

    testWidgets('a tag shows its documents', (tester) async {
      await pumpCloud(tester);
      await tester.tap(find.text('Tax'));
      expect(opened, [5]);
    });

    testWidgets('what arrives is added', (tester) async {
      final tags = FakeAllTags(tagsState());
      await pumpCloud(tester, tags);
      tags.become(
        tagsState(
          items: [
            ...fakeTagList,
            const DocumentTag(id: 20, name: 'More'),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('More'), findsOneWidget);
    });
  });

  for (final mode in TagsMode.values) {
    group('${mode.name}:', () {
      testWidgets('says that it is loading when there is nothing yet', (
        tester,
      ) async {
        await pump(
          tester,
          tags: FakeAllTags(
            tagsState(items: [], loading: true, complete: false),
          ),
          mode: FakeTagsMode(mode),
          settle: false,
        );
        expect(find.bySemanticsLabel(_l10n.loading), findsOneWidget);
        expect(find.text(_l10n.noTags), findsNothing);
        expect(find.byType(LinearProgressIndicator), findsNothing);
      });

      testWidgets('indicates that more is coming, over the tags', (
        tester,
      ) async {
        await pump(tester, mode: FakeTagsMode(mode));
        final before = tester.getTopLeft(find.text('Tax'));
        await pump(
          tester,
          tags: FakeAllTags(tagsState(loading: true)),
          mode: FakeTagsMode(mode),
          settle: false,
        );
        expect(find.bySemanticsLabel(_l10n.loadingMore), findsOneWidget);
        expect(tester.getTopLeft(find.text('Tax')), before);
      });

      testWidgets('says that there are none', (tester) async {
        await pump(
          tester,
          tags: FakeAllTags(tagsState(items: [])),
          mode: FakeTagsMode(mode),
        );
        expect(find.text(_l10n.noTags), findsOneWidget);
        expect(find.text(_l10n.retry), findsNothing);
      });

      for (final (Object error, text) in [
        (const NoConnectionException(), _l10n.tagsErrorConnection),
        (const RequestTimeoutException(), _l10n.tagsErrorConnection),
        (const ServerErrorException(), _l10n.tagsErrorOther),
        (Exception('private'), _l10n.tagsErrorOther),
      ]) {
        testWidgets('with nothing, can retry after ${error.runtimeType}', (
          tester,
        ) async {
          final tags = FakeAllTags(
            tagsState(items: [], complete: false, error: error),
          );
          await pump(tester, tags: tags, mode: FakeTagsMode(mode));
          expect(find.text(text), findsOneWidget);
          final before = tags.retries;
          await tester.tap(find.text(_l10n.retry));
          expect(tags.retries, before + 1);
        });
      }

      for (final (Object? error, complete, text) in [
        (const NoConnectionException(), true, _l10n.tagsOffline),
        (const RequestTimeoutException(), true, _l10n.tagsOffline),
        (const NoConnectionException(), false, _l10n.tagsOfflineIncomplete),
        (const ServerErrorException(), true, _l10n.tagsNotUpdated),
        (const ServerErrorException(), false, _l10n.tagsIncomplete),
        (null, false, _l10n.tagsIncomplete),
      ]) {
        testWidgets('below the tags, can retry after '
            '${error.runtimeType}, complete: $complete', (tester) async {
          final tags = FakeAllTags(tagsState(complete: complete, error: error));
          await pump(tester, tags: tags, mode: FakeTagsMode(mode));
          expect(find.text('Tax'), findsOneWidget);
          expect(find.text(text), findsOneWidget);
          final before = tags.retries;
          await tester.tap(find.text(_l10n.retry));
          expect(tags.retries, before + 1);
        });
      }

      testWidgets('the last one clears the system bar', (tester) async {
        tester.view.padding = const FakeViewPadding(bottom: 48);
        await pump(
          tester,
          tags: FakeAllTags(tagsState(items: manyTags(300))),
          mode: FakeTagsMode(mode),
        );
        await tester.drag(find.text('Tag 0005'), const Offset(0, -40000));
        await tester.pumpAndSettle();
        expect(
          tester.getBottomLeft(find.text('Tag 0300')).dy,
          lessThanOrEqualTo(phone.height - 48),
        );
      });

      testLayouts(
        page,
        overrides: () => tagsOverrides(mode: FakeTagsMode(mode)),
        content: fakeTagText,
      );

      group('with a message below the tags,', () {
        testLayouts(
          page,
          overrides: () => tagsOverrides(
            tags: FakeAllTags(
              tagsState(complete: false, error: const NoConnectionException()),
            ),
            mode: FakeTagsMode(mode),
          ),
          content: fakeTagText,
        );
      });
    });
  }

  group('with the keyboard,', () {
    testLayouts(
      page,
      overrides: tagsOverrides,
      open: (tester) async {
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await tester.enterText(find.byType(TextField), 'h');
        await tester.pumpAndSettle();
      },
      content: {...fakeTagText, 'h'},
    );
  });
}
