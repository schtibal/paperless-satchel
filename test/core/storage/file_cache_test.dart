import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';

import '../../support/fake_app_directories.dart';

void main() {
  late Directory folder;
  late Database raw;
  late AccountDatabase database;
  late FileCache cache;
  var now = DateTime.utc(2026, 12, 1, 9);

  final modified = DateTime.utc(2026, 11, 30, 13, 4, 9, 798, 525);
  const kind = CachedKind.thumbnail;

  FileCache open() =>
      FileCache(database: database, folder: folder, now: () => now);

  setUp(() {
    now = DateTime.utc(2026, 12, 1, 9);
    folder = Directory(p.join(fakeAppDirectories().cache.path, 'a'));
    raw = sqlite3.openInMemory();
    database = AccountDatabase(NativeDatabase.opened(raw), accountId: 'a');
    addTearDown(database.close);
    cache = open();
  });

  Future<File> save(int id, [List<int> bytes = const [1, 2, 3]]) =>
      cache.save(kind, id, modified: modified, bytes: bytes);

  Set<String> files() => {
    if (folder.existsSync())
      for (final entry in folder.listSync()) p.basename(entry.path),
  };

  Future<List<CachedFileRow>> entries() =>
      database.select(database.cachedFiles).get();

  test('what is not cached is not found', () async {
    expect(await cache.find(kind, 7), isNull);
  });

  test('what is saved is found, also after reopening', () async {
    await save(7);
    cache = open();
    await cache.clean();
    final found = (await cache.find(kind, 7))!;

    expect(found.file.readAsBytesSync(), [1, 2, 3]);
    expect(found.modified, modified);
    expect(found.downloaded, now);
    expect(await cache.find(kind, 8), isNull);
  });

  test('the entry holds what the manifest must', () async {
    final file = await save(7);
    final entry = (await entries()).single;

    expect(entry.kind, 'thumbnail');
    expect(entry.documentId, 7);
    expect(entry.modified, modified);
    expect(entry.modified.isUtc, isTrue);
    expect(entry.downloaded, now);
    expect(entry.fileName, p.basename(file.path));
  });

  test('a local time is kept as the same moment in UTC', () async {
    now = DateTime.utc(2026, 12, 1, 9).toLocal();
    await cache.save(kind, 7, modified: modified.toLocal(), bytes: [1]);
    final found = (await cache.find(kind, 7))!;
    expect(found.modified, modified);
    expect(found.downloaded, DateTime.utc(2026, 12, 1, 9));
  });

  test('another kind of the same document is an entry of its own', () async {
    await save(7);
    await database
        .into(database.cachedFiles)
        .insert(
          CachedFilesCompanion.insert(
            kind: 'made-up',
            documentId: 7,
            modified: modified,
            downloaded: now,
            fileName: 'other',
          ),
        );
    expect(await entries(), hasLength(2));
    expect(await cache.find(kind, 7), isNotNull);
  });

  test('saving again replaces entry and file, with a new name', () async {
    final first = await save(7);
    final later = modified.add(const Duration(microseconds: 1));
    final second = await cache.save(kind, 7, modified: later, bytes: [9]);

    expect(second.path, isNot(first.path));
    expect(files(), {p.basename(second.path)});
    expect((await entries()).single.modified, later);
    expect((await cache.find(kind, 7))!.file.readAsBytesSync(), [9]);
  });

  test('what is deleted is gone, and other kinds and documents stay', () async {
    await save(7);
    await save(8);
    await cache.save(CachedKind.document, 7, modified: modified, bytes: [4]);
    await cache.delete(kind, 7);

    expect(await cache.find(kind, 7), isNull);
    expect(await cache.find(kind, 8), isNotNull);
    expect(await cache.find(CachedKind.document, 7), isNotNull);
    expect(files(), hasLength(2));
    expect(await entries(), hasLength(2));
  });

  test('deleting what is not cached does nothing', () async {
    await save(8);
    await cache.delete(kind, 7);
    expect(await entries(), hasLength(1));
  });

  test('a document is an entry of the kind document', () async {
    final file = await cache.save(
      CachedKind.document,
      7,
      modified: modified,
      bytes: [4],
    );
    expect((await entries()).single.kind, 'document');
    expect(files(), {p.basename(file.path)});
  });

  test('an old file that cannot be deleted does not matter', () async {
    final first = await save(7);
    first.deleteSync();
    // Deleting fails on every platform, because it is not empty.
    Directory(p.join(first.path, 'x')).createSync(recursive: true);
    final second = await save(7, [9]);
    expect((await cache.find(kind, 7))!.file.path, second.path);
  });

  test('the name of a file says nothing about its document', () async {
    final file = await save(123456);
    expect(p.basename(file.path), matches(RegExp(r'^[0-9a-f]{32}$')));
  });

  test('a file that the system deleted is not found', () async {
    (await save(7)).deleteSync();
    expect(await cache.find(kind, 7), isNull);
  });

  test('it can be saved again after the folder is gone', () async {
    await save(7);
    folder.deleteSync(recursive: true);
    expect(await cache.find(kind, 7), isNull);
    await save(7, [4]);
    expect((await cache.find(kind, 7))!.file.readAsBytesSync(), [4]);
  });

  test('when the entry cannot be written, no file is left', () async {
    await database.customSelect('SELECT 1').get();
    raw.execute(
      'CREATE TRIGGER refuse BEFORE INSERT ON cached_files '
      "BEGIN SELECT RAISE(ABORT, 'refused'); END",
    );
    await expectLater(save(7), throwsA(anything));
    expect(files(), isEmpty);
    expect(await entries(), isEmpty);
  });

  test('when the file cannot be written, no entry is left', () async {
    folder.parent.createSync(recursive: true);
    File(folder.path).writeAsStringSync('in the way');
    await expectLater(save(7), throwsA(isA<FileSystemException>()));
    expect(await entries(), isEmpty);
  });

  test('cleaning deletes files without an entry, and the reverse', () async {
    final kept = await save(7);
    (await save(8)).deleteSync();
    File(p.join(folder.path, 'interrupted')).writeAsBytesSync([1]);
    await cache.clean();

    expect(files(), {p.basename(kept.path)});
    expect((await entries()).single.documentId, 7);
  });

  test('cleaning does without a folder', () async {
    await save(7);
    folder.deleteSync(recursive: true);
    await cache.clean();
    expect(await entries(), isEmpty);
  });

  test('clearing deletes all entries and files', () async {
    await save(7);
    await save(8);
    await cache.clear();
    expect(files(), isEmpty);
    expect(await entries(), isEmpty);
  });

  test('nothing is done after closing', () async {
    await save(7);
    await cache.close();
    for (final action in [
      () => cache.find(kind, 7),
      () => save(8),
      cache.clean,
      cache.clear,
    ]) {
      await expectLater(action(), throwsA(isA<CacheClosedException>()));
    }
    expect(files(), hasLength(1));
  });

  test('closing waits for what has begun', () async {
    final saving = save(7);
    await cache.close();
    await saving;
    expect(files(), hasLength(1));
    expect(await entries(), hasLength(1));
  });
}
