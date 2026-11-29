import 'dart:convert';

import 'paperless_api.dart';
import 'paperless_server.dart';
import 'synthetic_pdf.dart';

/// Documents that the reader may view. One more is private to the admin, and
/// one more is in the trash.
const readerDocumentCount = 12;

/// Builds the test data on an empty server. All of it is made up.
Future<void> buildSeedData(PaperlessApi api) => _Seed(api).build();

class _Seed {
  _Seed(this._api);

  final PaperlessApi _api;

  Future<int> _create(String kind, Map<String, Object?> fields) async {
    final response = await _api.post('$kind/', fields);
    return expectStatus(response, 201).object['id']! as int;
  }

  Future<void> build() async {
    final readerId = await _create('users', {
      'username': reader.name,
      'password': reader.password,
      'user_permissions': [
        for (final kind in [
          'correspondent',
          'customfield',
          'document',
          'documenttype',
          'note',
          'savedview',
          'storagepath',
          'tag',
          'uisettings',
        ])
          'view_$kind',
      ],
    });

    // No owner means that everyone with the permission can see it.
    Future<int> shared(
      String kind,
      String name, [
      Map<String, Object?>? more,
    ]) => _create(kind, {
      'name': name,
      'owner': null,
      'matching_algorithm': 0,
      ...?more,
    });

    final energy = await shared('correspondents', 'Northwind Energy');
    final clinic = await shared('correspondents', 'Harbour Clinic');
    final cafe = await shared('correspondents', 'Café Müller & Söhne');

    final invoice = await shared('document_types', 'Invoice');
    final letter = await shared('document_types', 'Letter');
    final receipt = await shared('document_types', 'Receipt');

    final inbox = await shared('tags', 'Inbox', {
      'is_inbox_tag': true,
      'color': '#a6cee3',
    });
    final finance = await shared('tags', 'Finance', {'color': '#33a02c'});
    final tax = await shared('tags', 'Tax', {
      'color': '#e31a1c',
      'parent': finance,
    });
    final health = await shared('tags', 'Health', {'color': '#ffff99'});

    final archive = await shared('storage_paths', 'By year', {
      'path': '{{ created_year }}/{{ title }}',
    });

    final amount = await _create('custom_fields', {
      'name': 'Amount',
      'data_type': 'monetary',
    });
    final due = await _create('custom_fields', {
      'name': 'Due',
      'data_type': 'date',
    });
    final paid = await _create('custom_fields', {
      'name': 'Paid',
      'data_type': 'boolean',
    });

    Future<int> upload(
      String title,
      String created, {
      List<List<String>>? pages,
      Map<String, Object?> details = const {},
    }) async {
      final slug = _slug(title, created);
      final id = await _api.upload(
        '$slug.pdf',
        buildPdf(
          title: slug,
          pages:
              pages ??
              [
                ['Sample document', slug, 'Made up for tests.'],
              ],
        ),
        fields: {
          'title': [title],
          'created': [created],
        },
      );
      // The inbox tag is added on upload. Setting the tags here replaces it.
      await _update(id, {'tags': <int>[], 'owner': null, ...details});
      return id;
    }

    final january = await upload(
      'Electricity bill January',
      '2026-01-15',
      details: {
        'correspondent': energy,
        'document_type': invoice,
        'tags': [finance, tax],
        'archive_serial_number': 1001,
        'custom_fields': [
          {'field': amount, 'value': 'EUR84.20'},
          {'field': due, 'value': '2026-02-01'},
          {'field': paid, 'value': true},
        ],
      },
    );
    await _create2xx('documents/$january/notes/', {
      'note': 'Paid by transfer.',
    });
    await upload(
      'Electricity bill February',
      '2026-02-15',
      details: {
        'correspondent': energy,
        'document_type': invoice,
        'tags': [finance, inbox],
        'custom_fields': [
          {'field': amount, 'value': 'EUR79.95'},
          {'field': paid, 'value': false},
        ],
      },
    );
    await upload(
      'Electricity contract',
      '2024-06-01',
      pages: [
        for (var page = 1; page <= 5; page++)
          ['Sample contract', 'Page $page of 5', 'Made up for tests.'],
      ],
      details: {
        'correspondent': energy,
        'storage_path': archive,
        'archive_serial_number': 1002,
      },
    );
    await upload(
      'Appointment confirmation',
      '2025-11-03',
      details: {
        'correspondent': clinic,
        'document_type': letter,
        'tags': [health],
      },
    );
    await upload(
      'Blood test results',
      '2025-11-20',
      pages: [
        ['Sample results', 'Everything is made up.'],
        ['Second page'],
      ],
      details: {
        'correspondent': clinic,
        'tags': [health, inbox],
      },
    );
    await upload(
      'Café receipt',
      '2026-03-08',
      pages: [
        ['Café Müller & Söhne', 'Crème brûlée 4,50', 'Merci (à bientôt)'],
      ],
      details: {'correspondent': cafe, 'document_type': receipt},
    );
    await upload(
      '領収書 2026年3月',
      '2026-03-09',
      details: {'document_type': receipt},
    );
    await upload(
      'رسالة من المدرسة',
      '2025-09-01',
      details: {'document_type': letter},
    );
    await upload(
      'A long title that does not fit on one line of a phone. ${'Really. ' * 8}'
          .trim(),
      '2023-12-31',
    );
    await upload('Oldest document', '1999-12-31');
    await upload('No details', '2025-05-05');
    final note = await _api.upload(
      'plain-text-note.txt',
      utf8.encode('A plain text document.\nMade up for tests.\n'),
      fields: {
        'title': ['Plain text note'],
        'created': ['2025-07-07'],
      },
    );
    await _update(note, {'tags': <int>[], 'owner': readerId});

    final adminId = await _ownId();
    await upload(
      'Private to the admin',
      '2025-08-08',
      details: {'owner': adminId},
    );
    final trashed = await upload('In the trash', '2025-10-10');
    expectStatus(await _api.delete('documents/$trashed/'), 204);

    await _create('saved_views', {
      'name': 'Unpaid invoices',
      'owner': null,
      'sort_field': 'created',
      'sort_reverse': true,
      'filter_rules': [
        {'rule_type': 4, 'value': '$invoice'},
        {'rule_type': 6, 'value': '$inbox'},
      ],
    });
  }

  Future<void> _update(int id, Map<String, Object?> fields) async {
    expectStatus(await _api.patch('documents/$id/', fields), 200);
  }

  Future<void> _create2xx(String path, Map<String, Object?> fields) async {
    final response = await _api.post(path, fields);
    if (response.status ~/ 100 != 2) expectStatus(response, 201);
  }

  Future<int> _ownId() async {
    final response = expectStatus(await _api.get('ui_settings/'), 200);
    final user = response.object['user']! as Map<String, Object?>;
    return user['id']! as int;
  }
}

/// A file name for [title]. The date makes it unique when no letters remain.
String _slug(String title, String created) {
  final letters = title
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final short = letters.length > 40 ? letters.substring(0, 40) : letters;
  return '$created-$short';
}
