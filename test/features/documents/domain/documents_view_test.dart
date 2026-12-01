import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/domain/documents_view.dart';

void main() {
  test('every view can be stored and read', () {
    for (final view in DocumentsView.values) {
      expect(DocumentsView.parse(view.saved), view);
    }
  });

  for (final saved in [null, '', 'of a newer app']) {
    test('$saved is no choice', () {
      expect(DocumentsView.parse(saved), isNull);
    });
  }

  test('the width decides until the user does', () {
    expect(DocumentsView.standard(wide: false), DocumentsView.compact);
    expect(DocumentsView.standard(wide: true), DocumentsView.thumbnails);
  });

  test('there is a choice for each orientation', () {
    const none = ChosenViews();
    expect(none.of(landscape: false), isNull);
    expect(none.of(landscape: true), isNull);

    final one = none.choose(DocumentsView.list, landscape: true);
    expect(one.of(landscape: true), DocumentsView.list);
    expect(one.of(landscape: false), isNull);

    final both = one.choose(DocumentsView.thumbnails, landscape: false);
    expect(both.of(landscape: true), DocumentsView.list);
    expect(both.of(landscape: false), DocumentsView.thumbnails);
  });
}
