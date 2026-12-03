import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/display_field.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/server_user.dart';

const _all = ServerUser();

List<DisplayField> _fields(
  List<String>? saved, {
  ServerUser user = _all,
  Set<int> customFieldIds = const {4},
}) => displayFields(
  saved,
  defaults: dashboardDefaultFields,
  user: user,
  customFieldIds: customFieldIds,
);

void main() {
  group('a field', () {
    test('is read by the name of the web app', () {
      expect(
        {
          for (final name in [
            'title',
            'created',
            'added',
            'tag',
            'correspondent',
            'documenttype',
            'storagepath',
            'note',
            'owner',
            'shared',
            'asn',
            'pagecount',
          ])
            name: DisplayField.parse(name)?.kind,
        },
        {
          'title': FieldKind.title,
          'created': FieldKind.created,
          'added': FieldKind.added,
          'tag': FieldKind.tags,
          'correspondent': FieldKind.correspondent,
          'documenttype': FieldKind.documentType,
          'storagepath': FieldKind.storagePath,
          'note': FieldKind.notes,
          'owner': FieldKind.owner,
          'shared': FieldKind.shared,
          'asn': FieldKind.asn,
          'pagecount': FieldKind.pages,
        },
      );
    });

    test('of a custom field has its ID', () {
      expect(
        DisplayField.parse('custom_field_12'),
        const DisplayField(FieldKind.customField, 12),
      );
      expect(DisplayField.parse('custom_field_x'), isNull);
    });

    test('that is not known is null', () {
      expect(DisplayField.parse('score'), isNull);
      expect(DisplayField.parse(''), isNull);
    });

    test('needs the permission that the web app asks for', () {
      expect(const DisplayField(FieldKind.title).permission, isNull);
      expect(const DisplayField(FieldKind.shared).permission, isNull);
      expect(const DisplayField(FieldKind.tags).permission, 'view_tag');
      expect(
        const DisplayField(FieldKind.correspondent).permission,
        'view_correspondent',
      );
      expect(
        const DisplayField(FieldKind.documentType).permission,
        'view_documenttype',
      );
      expect(
        const DisplayField(FieldKind.storagePath).permission,
        'view_storagepath',
      );
      expect(const DisplayField(FieldKind.notes).permission, 'view_note');
      expect(const DisplayField(FieldKind.owner).permission, 'view_user');
      expect(
        const DisplayField(FieldKind.customField, 4).permission,
        'view_customfield',
      );
    });
  });

  group('the fields of a view', () {
    test('are those saved, in their order', () {
      expect(_fields(['asn', 'title', 'custom_field_4']), const [
        DisplayField(FieldKind.asn),
        DisplayField(FieldKind.title),
        DisplayField(FieldKind.customField, 4),
      ]);
    });

    test('are the defaults when none are saved', () {
      expect(_fields(null), dashboardDefaultFields);
      expect(_fields(const []), dashboardDefaultFields);
    });

    test('leave out those that are not known, or custom fields that are '
        'gone', () {
      expect(_fields(['score', 'title', 'custom_field_9']), const [
        DisplayField(FieldKind.title),
      ]);
    });

    test('leave out defaults that the user may not see', () {
      const user = ServerUser(permissions: {'view_tag'});
      expect(_fields(null, user: user), const [
        DisplayField(FieldKind.created),
        DisplayField(FieldKind.title),
        DisplayField(FieldKind.tags),
      ]);
    });

    test('leave out those that the user may not see', () {
      const user = ServerUser(permissions: {'view_document', 'view_tag'});
      expect(
        _fields([
          'title',
          'tag',
          'correspondent',
          'owner',
          'custom_field_4',
        ], user: user),
        const [DisplayField(FieldKind.title), DisplayField(FieldKind.tags)],
      );
    });
  });

  group('the user', () {
    test('is named by the first name, or else the username', () {
      expect(
        ServerUser.fromJson({
          'user': {'id': 1, 'username': 'jdoe', 'first_name': 'Jane'},
        }).displayName,
        'Jane',
      );
      expect(
        ServerUser.fromJson({
          'user': {'id': 1, 'username': 'jdoe', 'first_name': ' '},
        }).displayName,
        'jdoe',
      );
      expect(ServerUser.fromJson(const {}).displayName, isNull);
      expect(ServerUser.fromJson(null).displayName, isNull);
    });

    test('has the permissions of the settings', () {
      final user = ServerUser.fromJson({
        'permissions': ['view_tag', 'view_document', 7],
      });
      expect(user.permissions, {'view_tag', 'view_document'});
      expect(user.may('view_tag'), isTrue);
      expect(user.may('view_user'), isFalse);
    });

    test('may do everything when that is not known', () {
      expect(ServerUser.fromJson(const {}).permissions, isNull);
      expect(const ServerUser().may('view_user'), isTrue);
    });
  });

  group('the dashboard shows a view', () {
    SavedView view(String? mode) =>
        SavedView(id: 1, name: 'A', displayMode: mode);

    test('as a table when not set, as the web app does', () {
      expect(view(null).dashboardView, DocumentsView.list);
      expect(view('tiles').dashboardView, DocumentsView.list);
    });

    test('in its mode otherwise', () {
      expect(view('table').dashboardView, DocumentsView.list);
      expect(view('smallCards').dashboardView, DocumentsView.compact);
      expect(view('largeCards').dashboardView, DocumentsView.thumbnails);
    });
  });
}
