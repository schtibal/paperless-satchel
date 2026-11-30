import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/features/documents/data/document_files_repository.dart';
import 'package:paperless_satchel/features/documents/presentation/document_file_provider.dart';

import '../../../support/fake_app_directories.dart';
import '../../../support/fake_http_client.dart';

void main() {
  late FakeHttpClient fake;
  late ProviderContainer container;

  final key = (
    accountId: 'a',
    documentId: 7,
    modified: DateTime.utc(2026, 11, 30),
  );

  setUp(() {
    fake = FakeHttpClient()
      ..answer = (_) => http.StreamedResponse(
        Stream.value([1, 2]),
        200,
        headers: {'content-type': 'application/pdf'},
      );
    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWith(
          (ref, id) async => ApiClient(
            serverUrl: Uri.parse('https://docs.example.com/$id'),
            httpClient: fake,
            token: 'token',
          ),
        ),
        fileCacheProvider.overrideWith((ref, id) async {
          final database = AccountDatabase(
            NativeDatabase.memory(),
            accountId: id,
          );
          addTearDown(database.close);
          return FileCache(
            database: database,
            folder: fakeAppDirectories().cache,
          );
        }),
      ],
    );
    addTearDown(container.dispose);
  });

  /// Looks at the file until it is there, and then no more.
  Future<DocumentReady> ready() async {
    final ready = Completer<DocumentReady>();
    final looking = container.listen(documentFileProvider(key), (_, state) {
      if (state.value case final DocumentReady value when !ready.isCompleted) {
        ready.complete(value);
      }
    }, fireImmediately: true);
    try {
      return await ready.future.timeout(const Duration(seconds: 5));
    } finally {
      looking.close();
    }
  }

  Future<void> pause() =>
      Future<void>.delayed(const Duration(milliseconds: 100));

  test('is the file, from the server of the account', () async {
    expect((await ready()).file.readAsBytesSync(), [1, 2]);
    expect(fake.requests.single.url.path, '/a/api/documents/7/preview/');
  });

  test('is not downloaded again when it is looked at again', () async {
    await ready();
    await pause();
    await ready();
    expect(fake.requests, hasLength(1));
  });

  test('is an error when it fails, and not tried again by itself', () async {
    fake.answer = (_) => answer(500, '{}');
    final errors = <Object>[];
    container.listen(documentFileProvider(key), (_, state) {
      if (state.error case final error?) errors.add(error);
    });
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(errors, hasLength(1));
    expect(fake.requests, hasLength(1));
  });

  test('is cancelled when nobody looks any more', () async {
    fake.answer = (_) => Completer<http.StreamedResponse>().future;
    final looking = container.listen(documentFileProvider(key), (_, _) {});
    await pause();
    expect(fake.requests, hasLength(1));
    looking.close();
    await pause();
    expect(fake.aborted, 1);
  });

  test('is cancelled while data comes, when nobody looks any more', () async {
    final body = StreamController<List<int>>()..add([1]);
    addTearDown(() => unawaited(body.close()));
    fake.answer = (_) => http.StreamedResponse(
      body.stream,
      200,
      headers: {'content-type': 'application/pdf'},
    );
    final looking = container.listen(documentFileProvider(key), (_, _) {});
    await pause();
    looking.close();
    await pause();
    expect(fake.aborted, 1);
  });
}
