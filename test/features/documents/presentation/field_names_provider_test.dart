import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/presentation/field_names_provider.dart';

import '../../../support/fake_http_client.dart';

void main() {
  late FakeHttpClient http;
  late AccountDatabase database;
  late ProviderContainer container;
  late Map<String, String> typeNames;
  Completer<void>? held;

  setUp(() {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    typeNames = {'4': 'Invoice'};
    held = null;
    http = FakeHttpClient()
      ..answer = (request) async {
        await held?.future;
        final kind = request.url.pathSegments[1];
        return answer(
          200,
          jsonEncode({
            'count': 1,
            'next': null,
            'results': [
              if (kind == 'document_types')
                for (final MapEntry(:key, :value) in typeNames.entries)
                  {'id': int.parse(key), 'name': value},
            ],
          }),
        );
      };
    database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWith(
          (ref, id) async => ApiClient(
            serverUrl: Uri.parse('https://docs.example.com'),
            httpClient: http,
            token: 'token',
          ),
        ),
        accountDatabaseProvider.overrideWith((ref, id) async => database),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<void> settle() => pumpEventQueue(times: 50);

  test('are those of the server', () async {
    container.listen(fieldNamesNotifierProvider('a'), (_, _) {});
    await settle();
    expect(container.read(fieldNamesNotifierProvider('a')).documentTypes, {
      4: 'Invoice',
    });
  });

  test('those of the device come first', () async {
    await database.setSetting(
      'field_names',
      jsonEncode({
        'document_types': [
          {'id': 4, 'name': 'Bill'},
        ],
      }),
    );
    held = Completer<void>();
    container.listen(fieldNamesNotifierProvider('a'), (_, _) {});
    await settle();
    expect(container.read(fieldNamesNotifierProvider('a')).documentTypes, {
      4: 'Bill',
    });
    held!.complete();
    await settle();
    expect(container.read(fieldNamesNotifierProvider('a')).documentTypes, {
      4: 'Invoice',
    });
  });

  test('a refresh asks again', () async {
    container.listen(fieldNamesNotifierProvider('a'), (_, _) {});
    await settle();
    typeNames = {'4': 'Receipt'};
    await container.read(fieldNamesNotifierProvider('a').notifier).refresh();
    expect(container.read(fieldNamesNotifierProvider('a')).documentTypes, {
      4: 'Receipt',
    });
  });

  test('a failure keeps what there is', () async {
    container.listen(fieldNamesNotifierProvider('a'), (_, _) {});
    await settle();
    http.answer = (_) => answer(500, '{}');
    await container.read(fieldNamesNotifierProvider('a').notifier).refresh();
    expect(container.read(fieldNamesNotifierProvider('a')).documentTypes, {
      4: 'Invoice',
    });
  });
}
