import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/presentation/document_places.dart';
import 'package:paperless_satchel/features/documents/presentation/document_rows.dart';

/// Counts how often it is asked.
class _CountingPlaces extends RowPlaces {
  _CountingPlaces(super.heights);

  final asked = <int>[];

  @override
  double heightOf(int index) {
    asked.add(index);
    return super.heightOf(index);
  }
}

void main() {
  late ScrollController controller;

  setUp(() => controller = ScrollController());
  tearDown(() => controller.dispose());

  Widget window(Widget sliver) => Directionality(
    textDirection: TextDirection.ltr,
    child: CustomScrollView(
      controller: controller,
      slivers: [
        sliver,
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    ),
  );

  Widget rows(RowPlaces places) => window(
    DocumentRows(places: places, itemBuilder: (_, index) => Text('$index')),
  );

  Widget flutterRows(List<double> heights) => window(
    SliverVariedExtentList.builder(
      itemCount: heights.length,
      itemExtentBuilder: (index, _) =>
          index < heights.length ? heights[index] : null,
      itemBuilder: (_, index) => Text('$index'),
    ),
  );

  /// Where the rows are that have been built.
  Map<String, Rect> shown(WidgetTester tester) => {
    for (final element in find.byType(Text, skipOffstage: false).evaluate())
      (element.widget as Text).data!: switch (element.renderObject!
          as RenderBox) {
        final box => box.localToGlobal(Offset.zero) & box.size,
      },
  };

  final random = Random(1);
  for (final heights in [
    <double>[],
    <double>[50],
    [for (var i = 0; i < 12; i++) 40.0 + i],
    [for (var i = 0; i < 400; i++) 40 + random.nextDouble() * 60],
  ]) {
    testWidgets('${heights.length} rows are where Flutter has them', (
      tester,
    ) async {
      final places = RowPlaces(heights);
      // Flutter estimates it.
      final end = max(0.0, places.extent + 100 - 600);
      for (final offset in [0.0, 1.0, 51.0, 333.3, 5000.0, end]) {
        await tester.pumpWidget(flutterRows(heights));
        controller.jumpTo(min(offset, end));
        await tester.pump();
        final expected = shown(tester);

        await tester.pumpWidget(rows(places));
        await tester.pump();
        expect(shown(tester), expected, reason: 'at $offset');
        expect(controller.position.maxScrollExtent, closeTo(end, 1e-6));
      }
    });
  }

  testWidgets('scrolling asks only about rows near the window', (tester) async {
    final places = _CountingPlaces(List.filled(10000, 60));
    await tester.pumpWidget(rows(places));
    controller.jumpTo(500000);
    await tester.pump();
    places.asked.clear();
    for (var i = 0; i < 10; i++) {
      controller.jumpTo(controller.offset + 7);
      await tester.pump();
    }
    expect(places.asked.length, lessThan(10 * 200));
  });

  testWidgets('more rows below do not end a fling', (tester) async {
    await tester.pumpWidget(rows(RowPlaces(List.filled(100, 60))));
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -300),
      3000,
    );
    await tester.pump(const Duration(milliseconds: 50));
    final before = controller.offset;
    await tester.pumpWidget(rows(RowPlaces(List.filled(200, 60))));
    expect(controller.offset, closeTo(before, 1));
    expect(controller.position.isScrollingNotifier.value, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.offset, greaterThan(before + 50));
    await tester.pumpAndSettle();
  });

  testWidgets('follow when heights and number change', (tester) async {
    await tester.pumpWidget(rows(RowPlaces(List.filled(100, 60))));
    controller.jumpTo(5000);
    await tester.pump();
    await tester.pumpWidget(rows(RowPlaces(List.filled(20, 40))));
    await tester.pump();
    expect(controller.position.maxScrollExtent, 20 * 40 + 100 - 600);
    expect(find.text('19'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
