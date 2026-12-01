@Tags(['contract'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/network/server_api.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/documents/data/names_repository.dart';

import '../tools/src/paperless_api.dart';
import '../tools/src/paperless_server.dart';
import '../tools/src/seed_data.dart';
import '../tools/src/synthetic_pdf.dart';
import 'support/server.dart';

void main() {
  final httpClient = createHttpClient();
  tearDownAll(httpClient.close);

  var refusals = 0;
  setUp(() => refusals = 0);

  ApiClient clientWith(String? token, {Uri? server, Duration? timeLimit}) =>
      ApiClient(
        serverUrl: server ?? serverUrl,
        httpClient: httpClient,
        token: token,
        onTokenRefused: () => refusals++,
        timeLimit: timeLimit ?? const Duration(seconds: 30),
      );

  ServerApi serverApi([Uri? server]) =>
      ServerApi(serverUrl: server ?? serverUrl, httpClient: httpClient);

  final client = clientWith(readerApi.token);

  group('the check', () {
    test('accepts the server', () => serverApi().check());

    test('refuses a path without the API', () async {
      await expectLater(
        serverApi(serverUrl.replace(path: '/nothing')).check(),
        throwsA(isA<NotPaperlessException>()),
      );
    });
  });

  group('the login', () {
    test('returns the token', () async {
      final token = await serverApi().logIn(
        username: reader.name,
        password: reader.password,
      );
      expect(token, readerApi.token);
    });

    test('says when it is wrong', () async {
      await expectLater(
        serverApi().logIn(username: reader.name, password: 'wrong'),
        throwsA(isA<WrongLoginException>()),
      );
    });

    test('says when something is missing', () async {
      await expectLater(
        serverApi().logIn(username: reader.name, password: ''),
        throwsA(isA<WrongLoginException>()),
      );
    });
  });

  group('documents', () {
    final repository = DocumentsRepository(client);

    test('can be read page by page', () async {
      final titles = <String>[];
      var more = true;
      for (var number = 1; more; number++) {
        final page = await repository.page(number, pageSize: 5);
        expect(page.count, readerDocumentCount);
        titles.addAll(page.items.map((document) => document.title));
        more = page.hasNext;
      }
      expect(titles, hasLength(readerDocumentCount));
      expect(titles, contains('領収書 2026年3月'));
    });

    test('are there once, and the last added first', () async {
      final ids = <int>[];
      for (var number = 1; number <= 3; number++) {
        final page = await repository.page(number, pageSize: 5);
        ids.addAll([for (final document in page.items) document.id]);
      }
      final all = expectStatus(
        await readerApi.get('documents/', {'page_size': '100'}),
        200,
      ).results;
      final added = {
        for (final document in all)
          document['id']! as int: DateTime.parse('${document['added']}'),
      };
      expect(added, hasLength(readerDocumentCount));
      expect(
        ids,
        added.keys.toList()..sort((a, b) => added[b]!.compareTo(added[a]!)),
      );
    });

    test('follow the time they were added, also between pages', () async {
      final made = <int>{};
      addTearDown(() async {
        for (final id in made) {
          await adminApi.delete('documents/$id/');
        }
      });
      for (var number = 1; number <= 4; number++) {
        made.add(
          await adminApi.upload(
            'added-$number.pdf',
            buildPdf(
              title: 'Added $number',
              pages: [
                ['Uploaded by a contract test.', '$number'],
              ],
            ),
            fields: {
              'title': ['Added $number'],
              // The other way around.
              'created': ['2027-01-0${5 - number}'],
            },
          ),
        );
      }
      final documents = DocumentsRepository(clientWith(adminApi.token));
      for (final size in [1, 2, 3, 100]) {
        final found = <int>[];
        for (var number = 1; found.length < made.length; number++) {
          final page = await documents.page(number, pageSize: size);
          found.addAll([
            for (final document in page.items)
              if (made.contains(document.id)) document.id,
          ]);
          if (!page.hasNext) break;
        }
        expect(found, made.toList().reversed, reason: 'pages of $size');
      }
    }, timeout: uploadTimeout);

    test('have no page after the last', () async {
      await expectLater(
        repository.page(4, pageSize: 5),
        throwsA(isA<NotFoundException>()),
      );
    });

    test('have their details', () async {
      final page = await repository.page(1, pageSize: 100);
      final bill = page.items.firstWhere(
        (document) => document.title == 'Electricity bill January',
      );
      expect(bill.created, DateTime(2026, 1, 15));
    });

    test('have a thumbnail', () async {
      final document = (await repository.page(1)).items.first;
      final bytes = await client.getFile(
        'documents/${document.id}/thumb/',
        type: 'image/',
      );
      expect(latin1.decode(bytes.sublist(8, 12)), 'WEBP');
    });

    test('without one are not found', () async {
      await expectLater(
        client.getFile('documents/999999/thumb/', type: 'image/'),
        throwsA(isA<NotFoundException>()),
      );
    });

    group('have a file, and', () {
      Future<int> idOf(String title) async => (await repository.page(
        1,
        pageSize: 100,
      )).items.firstWhere((document) => document.title == title).id;

      test('a PDF is downloaded with its progress', () async {
        final progress = <(int, int?)>[];
        final bytes = await client.getFile(
          'documents/${await idOf('Electricity bill January')}/preview/',
          type: 'application/pdf',
          onProgress: (received, total) => progress.add((received, total)),
        );
        expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
        expect(progress.first.$1, 0);
        expect(progress.last.$1, bytes.length);
        expect(progress.last.$2, anyOf(isNull, bytes.length));
      });

      test('text is refused, and the next request works', () async {
        await expectLater(
          client.getFile(
            'documents/${await idOf('Plain text note')}/preview/',
            type: 'application/pdf',
          ),
          throwsA(isA<WrongFileTypeException>()),
        );
        await client.get('tags/');
      });

      test('what does not exist is not found', () async {
        await expectLater(
          client.getFile('documents/999999/preview/', type: 'application/pdf'),
          throwsA(isA<NotFoundException>()),
        );
      });
    });

    test('say when they were modified, which a change changes', () async {
      final id = await adminApi.upload(
        'modified-test.pdf',
        buildPdf(
          title: 'Modified test',
          pages: [
            ['Uploaded to see when it was modified.'],
          ],
        ),
        fields: {
          'title': ['Before'],
        },
      );
      final documents = DocumentsRepository(clientWith(adminApi.token));
      Future<DateTime> modified() async => (await documents.page(
        1,
        pageSize: 100,
      )).items.firstWhere((document) => document.id == id).modified;

      final before = await modified();
      expect(before.isUtc, isTrue);
      expect(await modified(), before);
      expectStatus(
        await adminApi.patch('documents/$id/', {'title': 'After'}),
        200,
      );
      expect((await modified()).isAfter(before), isTrue);
      expect((await adminApi.delete('documents/$id/')).status, 204);
    }, timeout: uploadTimeout);

    test('end with a page that is not found', () async {
      await expectLater(repository.page(99), throwsA(isA<NotFoundException>()));
    });
  });

  group('names', () {
    final names = NamesRepository(client);

    test('of the correspondent and tags of documents can be read', () async {
      final page = await DocumentsRepository(client).page(1, pageSize: 100);
      final documents = {
        for (final document in page.items) document.title: document,
      };
      final correspondents = await names.correspondents({
        for (final document in page.items) ?document.correspondentId,
      });
      final tags = await names.tags({
        for (final document in page.items) ...document.tagIds,
      });

      final bill = documents['Electricity bill January']!;
      expect(correspondents[bill.correspondentId], 'Northwind Energy');
      // Tax is below Finance on the server.
      expect(
        {for (final id in bill.tagIds) tags[id]!.name: tags[id]!.color},
        {'Finance': 0xFF33A02C, 'Tax': 0xFFE31A1C},
      );
      expect(correspondents.values, hasLength(3));
      expect(tags.values, hasLength(4));

      final none = documents['No details']!;
      expect(none.correspondentId, isNull);
      expect(none.tagIds, isEmpty);
    });

    test('are only those asked for', () async {
      final all = expectStatus(await readerApi.get('tags/'), 200).results;
      final id = all.firstWhere((tag) => tag['name'] == 'Finance')['id']!;
      expect((await names.tags({id as int, 999999})).keys, [id]);
    });

    test('of others are left out', () async {
      for (final (kind, read) in [
        ('tags', (NamesRepository names, int id) => names.tags({id})),
        (
          'correspondents',
          (NamesRepository names, int id) => names.correspondents({id}),
        ),
      ]) {
        final created = await adminApi.post('$kind/', {
          'name': 'Hidden from the reader',
          'matching_algorithm': 0,
        });
        final id = expectStatus(created, 201).object['id']! as int;
        final admins = NamesRepository(clientWith(adminApi.token));
        expect(await read(admins, id), hasLength(1));
        expect(await read(names, id), isEmpty);
        expect((await adminApi.delete('$kind/$id/')).status, 204);
      }
    });

    test('can be asked for with many IDs', () async {
      final tags = await names.tags({for (var id = 1; id <= 1000; id++) id});
      expect(tags.values, hasLength(4));
    });
  });

  test('a change without permission is refused', () async {
    await expectLater(
      client.post('tags/', {'name': 'Not allowed'}),
      throwsA(isA<NoPermissionException>()),
    );
  });

  test('what does not exist below the API is an unexpected answer', () async {
    await expectLater(
      client.get('nothing/'),
      throwsA(isA<UnexpectedAnswerException>()),
    );
  });

  test('a refused token is reported', () async {
    await expectLater(
      clientWith('0' * 40).get('documents/'),
      throwsA(isA<TokenRefusedException>()),
    );
    expect(refusals, 1);
  });

  test('a request can be cancelled', () async {
    final cancel = Completer<void>();
    final result = expectLater(
      client.get('documents/', cancel: cancel.future),
      throwsA(isA<RequestCancelledException>()),
    );
    cancel.complete();
    await result;
    expect(refusals, 0);
  });

  test('a server that does not answer is a timeout', () async {
    final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(silent.close);
    final connections = <Socket>[];
    silent.listen(connections.add);
    addTearDown(() {
      for (final connection in connections) {
        connection.destroy();
      }
    });

    await expectLater(
      clientWith(
        'made-up',
        server: serverUrl.replace(port: silent.port),
        timeLimit: const Duration(milliseconds: 300),
      ).get('documents/'),
      throwsA(isA<RequestTimeoutException>()),
    );
  });

  test('a port where nothing listens is no connection', () async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();

    await expectLater(
      clientWith('made-up', server: serverUrl.replace(port: port)).get('tags/'),
      throwsA(isA<NoConnectionException>()),
    );
  });

  test('the test client and the app agree', () async {
    final tags = expectStatus(await readerApi.get('tags/'), 200).object;
    expect((await client.get('tags/'))['count'], tags['count']);
  });
}
