import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/presentation/document_navigation.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_handle.dart';

class _Actions implements PdfActions {
  final calls = <String>[];

  @override
  Future<List<PdfOutlineEntry>> outline() async => const [
    PdfOutlineEntry('One', page: 1),
  ];

  @override
  void goToPage(int page) => calls.add('page $page');

  @override
  void search(String text, {required int fromPage}) =>
      calls.add('search $text from $fromPage');

  @override
  void nextMatch() => calls.add('next');

  @override
  void previousMatch() => calls.add('previous');

  @override
  void endSearch() => calls.add('end');
}

void main() {
  late _Actions actions;
  late PdfHandle handle;
  late DocumentNavigation navigation;

  setUp(() {
    actions = _Actions();
    handle = PdfHandle()..attach(actions);
    navigation = DocumentNavigation(handle)..shown(3, 10);
  });

  group('the handle', () {
    test('passes requests to the widget', () async {
      handle
        ..goToPage(4)
        ..search('bill', fromPage: 2)
        ..nextMatch()
        ..previousMatch()
        ..endSearch();
      expect(actions.calls, [
        'page 4',
        'search bill from 2',
        'next',
        'previous',
        'end',
      ]);
      expect(await handle.outline(), const [PdfOutlineEntry('One', page: 1)]);
    });

    test('does nothing without a widget, or after it left', () async {
      handle.detach(actions);
      handle.goToPage(4);
      expect(actions.calls, isEmpty);
      expect(await handle.outline(), isEmpty);
    });

    test('tells what the search found', () {
      var heard = 0;
      handle.addListener(() => heard++);
      const state = PdfSearchState(active: true, count: 3, current: 0);
      handle.report(state);
      expect(handle.searchState, state);
      expect(heard, 1);
    });

    test('a widget that left no longer counts', () {
      final other = _Actions();
      handle
        ..attach(other)
        ..detach(actions)
        ..goToPage(2);
      expect(other.calls, ['page 2']);
    });
  });

  group('navigation', () {
    test('a jump keeps the page to go back to', () {
      expect(navigation.jumpTo(7), isTrue);
      expect(actions.calls, ['page 7']);
      expect(navigation.returnPage, 3);
      navigation.shown(7, 10);

      navigation.goBack();
      expect(actions.calls.last, 'page 3');
      expect(navigation.returnPage, isNull);
    });

    test('several jumps go back one after another', () {
      navigation.jumpTo(7);
      navigation.shown(7, 10);
      navigation.jumpTo(9);
      navigation.shown(9, 10);
      expect(navigation.returnPage, 7);
      navigation.goBack();
      navigation.shown(7, 10);
      expect(navigation.returnPage, 3);
    });

    test('a page that does not exist does nothing', () {
      expect(navigation.jumpTo(11), isFalse);
      expect(navigation.jumpTo(0), isFalse);
      expect(actions.calls, isEmpty);
      expect(navigation.returnPage, isNull);
    });

    test('a jump to the page shown keeps nothing', () {
      expect(navigation.jumpTo(3), isTrue);
      expect(navigation.returnPage, isNull);
    });

    test('says when the page changes', () {
      var heard = 0;
      navigation.addListener(() => heard++);
      navigation.shown(4, 10);
      expect(navigation.page, 4);
      expect(navigation.count, 10);
      expect(heard, 1);
    });
  });
}
