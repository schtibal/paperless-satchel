import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_page.dart';

import '../../../support/fake_correspondents.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

/// Keeping the place while the list changes.
void main() {
  Correspondent one(int id) => Correspondent(
    id: id,
    name: 'Name ${'$id'.padLeft(4, '0')}',
    documentCount: 1,
  );

  List<Correspondent> every(int step, {int to = 400}) => [
    for (var id = step; id <= to; id += step) one(id),
  ];

  late FakeCorrespondents fake;

  Future<void> pump(WidgetTester tester, List<Correspondent> all) {
    fake = FakeCorrespondents(all: all);
    tester.setWindow(phone);
    return tester.pumpApp(
      CorrespondentsPage(accountId: 'a', onOpen: (_) {}),
      overrides: [correspondentsOverride(fake)],
    );
  }

  Finder row(int id) => find.text(one(id).name);

  /// The first that can be seen, and where.
  (int, double) first(WidgetTester tester) {
    final window = tester.getRect(find.byType(ListView));
    for (var id = 1; id <= 400; id++) {
      if (row(id).evaluate().isEmpty) continue;
      final rect = tester.getRect(row(id));
      // The name is in the upper half of its row.
      if (rect.bottom >= window.top + 2) return (id, rect.top);
    }
    fail('Nothing can be seen');
  }

  testWidgets('stays when others arrive above and below', (tester) async {
    await pump(tester, every(10));
    await tester.drag(find.byType(ListView), const Offset(0, -1033));
    await tester.pumpAndSettle();
    final (id, top) = first(tester);
    expect(id, greaterThan(50));

    for (final step in [5, 2, 1]) {
      fake.become(every(step));
      await tester.pumpAndSettle();
      expect(tester.getRect(row(id)).top, moreOrLessEquals(top));
    }
  });

  testWidgets('stays at the top too', (tester) async {
    await pump(tester, every(10));
    final (id, top) = first(tester);
    fake.become(every(1));
    await tester.pumpAndSettle();
    expect(tester.getRect(row(id)).top, moreOrLessEquals(top));
  });

  testWidgets('stays when others go, and when itself is updated', (
    tester,
  ) async {
    await pump(tester, every(1));
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    final (id, top) = first(tester);
    fake.become([
      for (final item in every(1))
        if (item.id == id)
          item.copyWith(documentCount: 77)
        else if (item.id.isEven || item.id > id)
          item,
    ]);
    await tester.pumpAndSettle();
    expect(tester.getRect(row(id)).top, moreOrLessEquals(top));
    expect(find.text('77 documents'), findsOneWidget);
  });

  testWidgets('when the first is gone, the next one is first', (tester) async {
    await pump(tester, every(1));
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    final (id, _) = first(tester);
    fake.become([
      for (final item in every(1))
        if (item.id < id - 5 || item.id > id + 2) item,
    ]);
    await tester.pumpAndSettle();
    final (now, _) = first(tester);
    expect(now, inInclusiveRange(id + 3, id + 4));
  });

  testWidgets('a list that became short shows its end', (tester) async {
    await pump(tester, every(1));
    await tester.drag(find.byType(ListView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    fake.become(every(10));
    await tester.pumpAndSettle();
    expect(row(400), findsOneWidget);
    expect(tester.takeException(), isNull);
    final window = tester.getRect(find.byType(ListView));
    expect(tester.getRect(row(400)).bottom, greaterThan(window.bottom - 100));
  });

  testWidgets('does not stop a drag', (tester) async {
    await pump(tester, every(10));
    final gesture = await tester.startGesture(const Offset(200, 600));
    await gesture.moveBy(const Offset(0, -300));
    await tester.pump();
    final (id, top) = first(tester);
    fake.become(every(1));
    await tester.pump();
    expect(tester.getRect(row(id)).top, moreOrLessEquals(top));
    await gesture.moveBy(const Offset(0, 50));
    await tester.pump();
    expect(tester.getRect(row(id)).top, moreOrLessEquals(top + 50));
    await gesture.up();
  });

  testWidgets('does not stop a fling, or throw it back', (tester) async {
    await pump(tester, every(2));
    await tester.fling(find.byType(ListView), const Offset(0, -300), 2000);
    await tester.pump(const Duration(milliseconds: 100));
    final (id, top) = first(tester);
    fake.become(every(1));
    await tester.pump();
    expect(tester.getRect(row(id)).top, moreOrLessEquals(top, epsilon: 60));
    final (before, _) = first(tester);
    await tester.pumpAndSettle();
    final (after, _) = first(tester);
    expect(after, greaterThan(before + 1));
  });

  testWidgets('another order or filter starts at the top', (tester) async {
    await pump(tester, every(1));
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    fake.sortBy(const CorrespondentSort(descending: true));
    await tester.pumpAndSettle();
    expect(first(tester).$1, isNot(1));
    expect(row(400), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    fake.filterBy(const CorrespondentFilter(name: 'name 03'));
    await tester.pumpAndSettle();
    expect(row(399), findsOneWidget);
  });

  testWidgets('stays when the window turns', (tester) async {
    await pump(tester, every(1));
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    final (id, _) = first(tester);
    tester.setWindow(const Size(915, 412));
    await tester.pumpAndSettle();
    expect(first(tester).$1, id);
  });

  testWidgets('a tap on the status bar of iOS scrolls to the top', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 40);
    await pump(tester, every(1));
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.statusBar.name,
      SystemChannels.statusBar.codec.encodeMethodCall(
        const MethodCall('handleScrollToTop'),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(first(tester).$1, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
