import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/features/documents/data/document_files_repository.dart';

import '../../../support/fake_app_directories.dart';
import '../../../support/fake_file_cache.dart';
import '../../../support/fake_http_client.dart';

final _modified = DateTime.utc(2026, 11, 30, 13, 4, 9, 798, 525);
final _later = _modified.add(const Duration(microseconds: 1));

void main() {
  late FakeHttpClient fake;
  late FileCache cache;
  late Directory folder;
  late DocumentFilesRepository repository;

  http.StreamedResponse pdf(
    List<int> bytes, {
    String type = 'application/pdf',
  }) => http.StreamedResponse(
    Stream.value(bytes),
    200,
    contentLength: bytes.length,
    headers: {'content-type': type},
  );

  FileCache newCache(String account, Directory folder) {
    final database = AccountDatabase(
      NativeDatabase.memory(),
      accountId: account,
    );
    addTearDown(database.close);
    return fakeFileCache(database, folder);
  }

  DocumentFilesRepository create({FileCache? of}) => DocumentFilesRepository(
    client: ApiClient(
      serverUrl: Uri.parse('https://docs.example.com'),
      httpClient: fake,
      token: 'token',
    ),
    cache: of ?? cache,
  );

  setUp(() {
    fake = FakeHttpClient()..answer = (_) => pdf([1, 2, 3]);
    folder = fakeAppDirectories().cache;
    cache = newCache('a', folder);
    repository = create();
  });

  /// The contents that are offered.
  Future<List<List<int>>> contents({
    DateTime? modified,
    Future<void>? cancel,
    DocumentFilesRepository? of,
  }) async => [
    await for (final state in (of ?? repository).document(
      7,
      modified: modified ?? _modified,
      cancel: cancel,
    ))
      if (state is DocumentReady) state.bytes,
  ];

  Future<CachedFile?> cached() => cache.find(CachedKind.document, 7);

  Future<void> pause() =>
      Future<void>.delayed(const Duration(milliseconds: 100));

  test('is downloaded and cached', () async {
    expect(await contents(), [
      [1, 2, 3],
    ]);
    expect(fake.requests.single.url.path, '/api/documents/7/preview/');
    expect((await cached())!.modified, _modified);
  });

  test('tells its progress until there is a file', () async {
    final states = await repository.document(7, modified: _modified).toList();
    expect(
      [
        for (final state in states.whereType<DocumentDownloading>())
          (state.received, state.total),
      ],
      [(0, 3), (3, 3)],
    );
    expect(states.last, isA<DocumentReady>());
  });

  test('is not requested again, also after a restart', () async {
    await contents();
    repository = create();
    expect(await contents(), [
      [1, 2, 3],
    ]);
    expect(fake.requests, hasLength(1));
  });

  test('of a changed document is shown, and then replaced', () async {
    await contents();
    fake.answer = (_) => pdf([9]);
    final states = await repository.document(7, modified: _later).toList();
    // No progress in place of what is shown.
    expect(states, everyElement(isA<DocumentReady>()));
    expect(states, hasLength(2));
    expect((await cached())!.modified, _later);
    expect((await cached())!.bytes, [9]);
  });

  for (final status in [403, 404, 500]) {
    test('the old one stays when the new one fails with $status', () async {
      await contents();
      fake.answer = (_) => answer(status, '{}');
      expect(await contents(modified: _later), [
        [1, 2, 3],
      ]);
      expect((await cached())!.modified, _modified);
    });
  }

  test('without an old one, a failure is an error', () async {
    fake.answer = (_) => answer(500, '{}');
    await expectLater(contents(), throwsA(isA<ServerErrorException>()));
    expect(await cached(), isNull);
  });

  test('what is not a PDF is not stored', () async {
    fake.answer = (_) => pdf([1], type: 'text/plain');
    await expectLater(contents(), throwsA(isA<WrongFileTypeException>()));
    expect(await cached(), isNull);
  });

  test('is downloaded again when the system deleted it', () async {
    await contents();
    folder.listSync().single.deleteSync();
    expect(await contents(), [
      [1, 2, 3],
    ]);
    expect(fake.requests, hasLength(2));
  });

  test('is downloaded again when it was discarded', () async {
    await contents();
    await repository.discard(7);
    expect(await cached(), isNull);
    await contents();
    expect(fake.requests, hasLength(2));
  });

  test('a cancelled download leaves nothing', () async {
    final body = StreamController<List<int>>()..add([1]);
    addTearDown(() => unawaited(body.close()));
    fake.answer = (_) => http.StreamedResponse(
      body.stream,
      200,
      headers: {'content-type': 'application/pdf'},
    );
    final cancel = Completer<void>();
    final result = contents(cancel: cancel.future);
    await pause();
    cancel.complete();
    expect(await result, isEmpty);
    expect(fake.aborted, 1);
    expect(await cached(), isNull);
  });

  test('an interrupted download leaves nothing', () async {
    fake.answer = (_) => http.StreamedResponse(
      () async* {
        yield [1];
        throw http.ClientException('broken');
      }(),
      200,
      headers: {'content-type': 'application/pdf'},
    );
    await expectLater(contents(), throwsA(isA<NoConnectionException>()));
    expect(await cached(), isNull);
  });

  test('nothing is stored when the account is logged out meanwhile', () async {
    final response = Completer<http.StreamedResponse>();
    fake.answer = (_) => response.future;
    final result = expectLater(
      contents(),
      throwsA(isA<CacheClosedException>()),
    );
    await pause();
    await cache.close();
    response.complete(pdf([1]));
    await result;
  });

  test('two accounts have files of their own', () async {
    await contents();
    fake.answer = (_) => pdf([9]);
    expect(
      await contents(of: create(of: newCache('b', fakeAppDirectories().cache))),
      [
        [9],
      ],
    );
    expect((await cached())!.bytes, [1, 2, 3]);
  });

  test('a thumbnail is not taken for the document', () async {
    await cache.save(
      CachedKind.thumbnail,
      7,
      modified: _modified,
      bytes: Uint8List.fromList([5]),
    );
    expect(await contents(), [
      [1, 2, 3],
    ]);
  });
}
