import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/view_settings.dart';

/// In the order of the server, by name.
const _views = [
  SavedView(id: 4, name: 'Bills'),
  SavedView(id: 9, name: 'Inbox'),
  SavedView(id: 2, name: 'Taxes'),
  SavedView(id: 7, name: 'Travel'),
];

List<int> _ids(List<SavedView> views) => [for (final view in views) view.id];

void main() {
  group('settings', () {
    test('are read from settings.saved_views', () {
      expect(
        ViewSettings.fromJson({
          'sidebar_views_visible_ids': [4, 9],
          'sidebar_views_sort_order': [9, 4],
          'sidebar_views_show_count': false,
          'dashboard_views_visible_ids': [2],
          'dashboard_views_sort_order': [2, 7],
          'warn_on_unsaved_change': true,
        }),
        const ViewSettings(
          sidebarIds: [4, 9],
          sidebarOrder: [9, 4],
          showCounts: false,
          dashboardIds: [2],
          dashboardOrder: [2, 7],
        ),
      );
    });

    test('have their defaults when missing', () {
      expect(ViewSettings.fromJson(null), const ViewSettings());
      expect(ViewSettings.fromJson(const {}), const ViewSettings());
      expect(const ViewSettings().showCounts, isTrue);
    });

    test('that are not understood have their defaults', () {
      expect(
        ViewSettings.fromJson({
          'sidebar_views_visible_ids': 'all',
          'sidebar_views_sort_order': [9, 'x', null, 4],
          'sidebar_views_show_count': 'no',
        }),
        const ViewSettings(sidebarOrder: [9, 4]),
      );
      expect(ViewSettings.fromJson([1, 2]), const ViewSettings());
    });
  });

  group('arranged', () {
    test('only those that are visible', () {
      expect(_ids(arrangeViews(_views, visible: [2, 9], order: [])), [9, 2]);
    });

    test('none when none are visible', () {
      expect(arrangeViews(_views, visible: [], order: [4, 9]), isEmpty);
    });

    test('in the order, then the others in the order of the server', () {
      expect(_ids(arrangeViews(_views, visible: [4, 9, 2, 7], order: [7, 9])), [
        7,
        9,
        4,
        2,
      ]);
    });

    test('skips IDs of views that do not exist or cannot be seen', () {
      expect(
        _ids(arrangeViews(_views, visible: [4, 30, 2], order: [30, 2, 41])),
        [2, 4],
      );
    });

    test('in the order once, also when it repeats them', () {
      expect(_ids(arrangeViews(_views, visible: [4, 9], order: [9, 4, 9])), [
        9,
        4,
      ]);
    });

    test('in the sidebar and on the dashboard by their own settings', () {
      const settings = ViewSettings(
        sidebarIds: [4, 7],
        sidebarOrder: [7],
        dashboardIds: [9, 2],
        dashboardOrder: [2],
      );
      expect(_ids(settings.sidebar(_views)), [7, 4]);
      expect(_ids(settings.dashboard(_views)), [2, 9]);
    });
  });

  group('display mode', () {
    test('as the views of the browser', () {
      SavedView view(String? mode) =>
          SavedView(id: 1, name: 'A', displayMode: mode);
      expect(view('table').documentsView, DocumentsView.list);
      expect(view('smallCards').documentsView, DocumentsView.compact);
      expect(view('largeCards').documentsView, DocumentsView.thumbnails);
    });

    test('small cards when not set or not known, as in the web app', () {
      expect(
        const SavedView(id: 1, name: 'A').documentsView,
        DocumentsView.compact,
      );
      expect(
        const SavedView(id: 1, name: 'A', displayMode: 'tiles').documentsView,
        DocumentsView.compact,
      );
    });
  });
}
