import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/paper.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail_provider.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_app_directories.dart';
import '../../../support/fake_documents.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

/// A picture of one pixel.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
  'hgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  late File picture;

  setUp(() {
    final folder = fakeAppDirectories().cache..createSync(recursive: true);
    picture = File(p.join(folder.path, 'picture'))..writeAsBytesSync(_png);
  });

  /// Files are read outside the fake time of the test, in several steps.
  Future<void> readFiles(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  /// The browser, where [thumbnails] gives the one of a document.
  Future<void> pump(
    WidgetTester tester,
    Size size,
    Stream<File> Function(ThumbnailKey key) thumbnails,
  ) async {
    tester.setWindow(size);
    final overrides = <Override>[
      accountsNotifierProvider.overrideWith(
        () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
      ),
      documentsOverride(),
      thumbnailProvider.overrideWith((ref, key) => thumbnails(key)),
    ];
    await tester.pumpApp(
      const DocumentsPage(accountId: 'a'),
      overrides: overrides,
    );
    await readFiles(tester);
  }

  /// How many pictures are painted.
  int shown(WidgetTester tester) => tester
      .widgetList<RawImage>(find.byType(RawImage))
      .where((image) => image.image != null)
      .length;

  List<Size> papers(WidgetTester tester) => [
    for (final paper in find.byType(Paper).evaluate())
      (paper.renderObject! as RenderBox).size,
  ];

  for (final size in [phone, tablet]) {
    group('at $size', () {
      testWidgets('shows the thumbnail of each document', (tester) async {
        final keys = <ThumbnailKey>{};
        await pump(tester, size, (key) {
          keys.add(key);
          return Stream.value(picture);
        });
        expect(shown(tester), fakeDocuments.length);
        expect(keys, {
          for (final document in fakeDocuments)
            (
              accountId: 'a',
              documentId: document.id,
              modified: document.modified,
            ),
        });
      });

      testWidgets('shows the placeholder while it loads', (tester) async {
        await pump(
          tester,
          size,
          (_) => Stream.fromFuture(Completer<File>().future),
        );
        expect(shown(tester), 0);
        expect(find.byType(Paper), findsNWidgets(fakeDocuments.length));
      });

      testWidgets('a failure leaves the others', (tester) async {
        await pump(
          tester,
          size,
          (key) => key.documentId == fakeDocuments.first.id
              ? Stream.error(Exception('private'))
              : Stream.value(picture),
        );
        expect(shown(tester), fakeDocuments.length - 1);
        expect(find.byType(Paper), findsNWidgets(fakeDocuments.length));
        expect(find.textContaining('private'), findsNothing);
      });

      testWidgets('a file that is gone or damaged is a placeholder', (
        tester,
      ) async {
        final damaged = File('${picture.path}x')..writeAsStringSync('damaged');
        final gone = File('${picture.path}y');
        await pump(
          tester,
          size,
          (key) => Stream.value(
            key.documentId == fakeDocuments.first.id ? damaged : gone,
          ),
        );
        expect(tester.takeException(), isNull);
        // What Flutter shows instead, with the path, in debug builds.
        expect(find.byType(Placeholder), findsNothing);
        expect(shown(tester), 0);
        expect(find.byType(Paper), findsNWidgets(fakeDocuments.length));
      });

      testWidgets('the size stays the same', (tester) async {
        await pump(tester, size, (_) => const Stream.empty());
        final empty = papers(tester);
        await pump(tester, size, (_) => Stream.value(picture));
        expect(shown(tester), fakeDocuments.length);
        expect(papers(tester), empty);
      });
    });
  }

  testWidgets('the border of the paper is above the picture', (tester) async {
    await pump(tester, phone, (_) => Stream.value(picture));
    final borders = [
      for (final box in tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(Paper).first,
          matching: find.byType(DecoratedBox),
        ),
      ))
        if ((box.decoration as BoxDecoration).border != null) box.position,
    ];
    expect(borders, [DecorationPosition.foreground]);
  });

  testWidgets('is not read out', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, phone, (_) => Stream.value(picture));
    expect(shown(tester), fakeDocuments.length);
    expect(
      find.semantics.byPredicate((node) => node.flagsCollection.isImage),
      findsNothing,
    );
    semantics.dispose();
  });

  testWidgets('a new one replaces the old one', (tester) async {
    final other = File('${picture.path}2')..writeAsBytesSync(_png);
    final thumbnails = StreamController<File>.broadcast();
    addTearDown(thumbnails.close);
    await pump(tester, phone, (_) => thumbnails.stream);
    for (final file in [picture, other]) {
      thumbnails.add(file);
      await readFiles(tester);
      expect(shown(tester), fakeDocuments.length);
    }
  });

  testWidgets('only what is near the screen is asked for', (tester) async {
    final asked = <int>{};
    tester.setWindow(phone);
    await tester.pumpApp(
      const DocumentsPage(accountId: 'a'),
      overrides: [
        accountsNotifierProvider.overrideWith(
          () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
        ),
        documentsOverride(
          () => [
            for (var id = 0; id < 200; id++)
              fakeDocuments.first.copyWith(id: id),
          ],
        ),
        thumbnailProvider.overrideWith((ref, key) {
          asked.add(key.documentId);
          return const Stream.empty();
        }),
      ],
    );
    expect(asked, contains(0));
    expect(asked.length, lessThan(40));
  });
}
