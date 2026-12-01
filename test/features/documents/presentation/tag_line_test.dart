import 'package:flutter/rendering.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/presentation/tag_line.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

void main() {
  group('fitting', () {
    int fitting(List<double> widths, double available) => fittingTags(
      widths: widths,
      available: available,
      gap: 4,
      restWidth: (left) => 20,
    );

    for (final (widths, available, count) in [
      (<double>[], 100.0, 0),
      ([100.0], 100.0, 1),
      // The last needs no room for a rest.
      ([48.0, 48.0], 100.0, 2),
      ([48.0, 49.0], 100.0, 1),
      ([40.0, 30.0, 30.0], 100.0, 2),
      ([40.0, 33.0, 30.0], 100.0, 1),
      ([30.0, 30.0, 32.0], 100.0, 3),
      // Cut off.
      ([300.0], 100.0, 1),
      ([300.0, 10.0], 100.0, 1),
    ]) {
      test(
        '$count of $widths',
        () => expect(fitting(widths, available), count),
      );
    }
  });

  test('text can be read on every color', () {
    for (var red = 0; red <= 255; red += 15) {
      for (var green = 0; green <= 255; green += 15) {
        for (var blue = 0; blue <= 255; blue += 15) {
          final color = Color.fromARGB(255, red, green, blue);
          final lights = [
            color.computeLuminance(),
            textColorOn(color).computeLuminance(),
          ]..sort();
          expect(
            (lights[1] + 0.05) / (lights[0] + 0.05),
            greaterThanOrEqualTo(4.5),
            reason: '$color',
          );
        }
      }
    }
  });

  Future<void> pump(
    WidgetTester tester,
    List<DocumentTag> tags, {
    double width = 300,
    TextDirection textDirection = TextDirection.ltr,
  }) => tester.pumpApp(
    Scaffold(
      body: Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(
          width: width,
          child: TagLine(tags: tags),
        ),
      ),
    ),
    textDirection: textDirection,
  );

  testWidgets('shows tags in their colors', (tester) async {
    await pump(tester, const [
      DocumentTag(id: 1, name: 'Tax', color: 0xFFE31A1C),
      DocumentTag(id: 2, name: 'Health', color: 0xFFFFFF99),
      DocumentTag(id: 3, name: 'Odd'),
    ]);
    Color? background(String name) => tester
        .widgetList<DecoratedBox>(
          find.ancestor(
            of: find.text(name),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((box) => (box.decoration as BoxDecoration).color)
        .first;
    expect(background('Tax'), const Color(0xFFE31A1C));
    expect(background('Health'), const Color(0xFFFFFF99));
    expect(background('Odd'), isNotNull);
    expect(
      tester.widget<Text>(find.text('Health')).style!.color,
      textColorOn(const Color(0xFFFFFF99)),
    );
  });

  final many = [
    for (var i = 1; i <= 20; i++) DocumentTag(id: i, name: 'Number $i'),
  ];

  for (final width in [200.0, 300.0, 600.0]) {
    testWidgets('counts the rest at a width of $width', (tester) async {
      await pump(tester, many, width: width);
      final shown = [
        for (final tag in many)
          if (find.text(tag.name).evaluate().isNotEmpty) tag,
      ];
      expect(shown, isNotEmpty);
      expect(shown, many.take(shown.length));
      final rest = _l10n.moreTags(many.length - shown.length);
      expect(find.text(rest), findsOneWidget);
      expect(
        find.bySemanticsLabel(_l10n.moreTagsLabel(many.length - shown.length)),
        findsOneWidget,
      );
      expect(tester.getTopRight(find.text(rest)).dx, lessThanOrEqualTo(width));
      // All that is shown is whole.
      for (final tag in shown) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(tag.name),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
      }
    });
  }

  testWidgets('is as high with one tag as with many', (tester) async {
    await pump(tester, many);
    final height = tester.getSize(find.byType(TagLine)).height;
    await pump(tester, many.take(1).toList());
    expect(tester.getSize(find.byType(TagLine)).height, height);
    expect(height, greaterThan(0));
  });

  testWidgets('cuts off a tag that is too long, but not the rest', (
    tester,
  ) async {
    await pump(tester, [DocumentTag(id: 1, name: 'Very long ' * 20), ...many]);
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopRight(find.text(_l10n.moreTags(20))).dx,
      lessThanOrEqualTo(300),
    );
  });

  testWidgets('starts at the right, right to left', (tester) async {
    await pump(tester, const [
      DocumentTag(id: 1, name: 'First'),
      DocumentTag(id: 2, name: 'Second'),
    ], textDirection: TextDirection.rtl);
    expect(
      tester.getTopLeft(find.text('First')).dx,
      greaterThan(tester.getTopRight(find.text('Second')).dx),
    );
  });
}
