import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/features/documents/data/thumbnails_repository.dart';

import '../../../support/fake_app_directories.dart';
import '../../../support/fake_http_client.dart';

final _modified = DateTime.utc(2026, 11, 30, 13, 4, 9, 798, 525);
final _later = _modified.add(const Duration(microseconds: 1));

void main() {
  late FakeHttpClient fake;
  late FileCache cache;
  late ThumbnailsRepository repository;

  http.StreamedResponse image(List<int> bytes) => http.StreamedResponse(
    Stream.value(bytes),
    200,
    headers: {'content-type': 'image/webp'},
  );

  ThumbnailsRepository create() => ThumbnailsRepository(
    client: ApiClient(
      serverUrl: Uri.parse('https://docs.example.com'),
      httpClient: fake,
      token: 'token',
    ),
    cache: cache,
  );

  setUp(() {
    fake = FakeHttpClient()..answer = (_) => image([1, 2, 3]);
    final database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    cache = FileCache(database: database, folder: fakeAppDirectories().cache);
    repository = create();
  });

  /// The contents of the files that are offered, read when they are.
  Future<List<List<int>>> contents({
    int id = 7,
    DateTime? modified,
    Future<void>? cancel,
  }) => repository
      .thumbnail(id, modified: modified ?? _modified, cancel: cancel)
      .map((file) => file.readAsBytesSync() as List<int>)
      .toList();

  Future<CachedFile?> cached([int id = 7]) =>
      cache.find(CachedKind.thumbnail, id);

  test('is downloaded and cached', () async {
    expect(await contents(), [
      [1, 2, 3],
    ]);
    expect(fake.requests.single.url.path, '/api/documents/7/thumb/');
    expect((await cached())!.modified, _modified);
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
    fake.answer = (_) => image([9]);
    expect(await contents(modified: _later), [
      [1, 2, 3],
      [9],
    ]);
    expect((await cached())!.modified, _later);

    expect(await contents(modified: _later), [
      [9],
    ]);
    expect(fake.requests, hasLength(2));
  });

  test('an older state on the server counts as a change too', () async {
    await contents(modified: _later);
    await contents();
    expect(fake.requests, hasLength(2));
    expect((await cached())!.modified, _modified);
  });

  test('the old one stays when the new one fails', () async {
    await contents();
    fake.answer = (_) => answer(500, '{}');
    expect(await contents(modified: _later), [
      [1, 2, 3],
    ]);
    expect((await cached())!.modified, _modified);
    expect((await cached())!.file.existsSync(), isTrue);
  });

  test('without an old one, a failure is an error', () async {
    fake.answer = (_) => answer(500, '{}');
    await expectLater(contents(), throwsA(isA<ServerErrorException>()));
    expect(await cached(), isNull);
  });

  test('what is not an image is not cached', () async {
    fake.answer = (_) => answer(200, '{}');
    await expectLater(contents(), throwsA(isA<UnexpectedAnswerException>()));
    expect(await cached(), isNull);
  });

  test('is downloaded again when the system deleted it', () async {
    await contents();
    (await cached())!.file.deleteSync();
    expect(await contents(), [
      [1, 2, 3],
    ]);
    expect(fake.requests, hasLength(2));
  });

  test('at most four are downloaded at a time', () async {
    final answers = <Completer<http.StreamedResponse>>[];
    fake.answer = (_) {
      answers.add(Completer());
      return answers.last.future;
    };
    final all = [for (var id = 0; id < 6; id++) contents(id: id)];
    Future<void> waitFor(int requests) async {
      for (var i = 0; i < 100 && answers.length < requests; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    await waitFor(4);
    expect(answers, hasLength(4));
    answers[0].complete(image([0]));
    await waitFor(5);
    expect(answers, hasLength(5));
    for (var i = 1; i < 6; i++) {
      await waitFor(i + 1);
      answers[i].complete(image([i]));
    }
    expect(await Future.wait(all), hasLength(6));
  });

  test('a download can be cancelled', () async {
    fake.answer = (_) => Completer<http.StreamedResponse>().future;
    final cancel = Completer<void>();
    final result = contents(cancel: cancel.future);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(fake.requests, hasLength(1));
    cancel.complete();
    expect(await result, isEmpty);
    expect(fake.aborted, 1);
    expect(await cached(), isNull);
  });

  test('what is cancelled while it waits is not requested', () async {
    fake.answer = (_) => Completer<http.StreamedResponse>().future;
    final stop = Completer<void>();
    final running = [
      for (var id = 0; id < 4; id++) contents(id: id, cancel: stop.future),
    ];
    final cancel = Completer<void>();
    final waiting = contents(id: 5, cancel: cancel.future);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    cancel.complete();
    expect(await waiting, isEmpty);
    expect(fake.requests, hasLength(4));
    stop.complete();
    await Future.wait(running);
  });

  test('nothing is stored when the account is logged out meanwhile', () async {
    final response = Completer<http.StreamedResponse>();
    fake.answer = (_) => response.future;
    final result = expectLater(
      contents(),
      throwsA(isA<CacheClosedException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await cache.close();
    response.complete(image([1]));
    await result;
  });

  test('offers a file that exists', () async {
    final files = await repository.thumbnail(7, modified: _modified).toList();
    expect(files.single, isA<File>());
    expect(files.single.existsSync(), isTrue);
  });
}
