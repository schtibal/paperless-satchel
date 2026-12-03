import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show GeneratedDatabase, QueryExecutor;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/app_database.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/core/storage/database_opener.dart';
import 'package:paperless_satchel/core/storage/migrations.dart';

import '../../support/fake_app_directories.dart';

/// Adds a column, and fails afterwards when asked to.
class _AppDatabaseV2 extends AppDatabase {
  _AppDatabaseV2(super.executor, {this.fail = false});

  final bool fail;

  @override
  int get schemaVersion => 2;

  @override
  Map<int, MigrationStep> get steps => {
    2: (_) async {
      await customStatement('ALTER TABLE accounts ADD COLUMN note TEXT');
      if (fail) throw StateError('broken migration');
    },
  };
}

class _AppDatabaseWithoutStep extends AppDatabase {
  _AppDatabaseWithoutStep(super.executor);

  @override
  int get schemaVersion => 2;
}

void main() {
  late File file;
  final key = newDatabaseKey();

  setUp(() {
    file = File(p.join(fakeAppDirectories().databases.path, 'test.db'));
  });

  Future<QueryExecutor> open({String? withKey, int version = 1}) =>
      openEncrypted(file, key: withKey ?? key, schemaVersion: version);

  Future<QueryExecutor> openAccount() =>
      open(version: AccountDatabase.currentVersion);

  /// Opens, uses and closes a database.
  Future<T> use<D extends GeneratedDatabase, T>(
    D database,
    Future<T> Function(D database) action,
  ) async {
    try {
      await openNow(database);
      return await action(database);
    } finally {
      await database.close();
    }
  }

  Future<void> createAppDatabase() async {
    await use(AppDatabase(await open()), (database) async {
      await database
          .into(database.accounts)
          .insert(
            AccountsCompanion.insert(
              id: 'a',
              serverUrl: 'https://docs.example.com',
              username: 'user',
            ),
          );
      await database.setSetting('theme', 'dark');
    });
  }

  int userVersion() {
    final database = sqlite3.open(file.path)
      ..execute('PRAGMA key = "x\'$key\'"');
    try {
      return database.userVersion;
    } finally {
      database.close();
    }
  }

  test('a new key has 256 bits and is different each time', () {
    expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(newDatabaseKey(), isNot(key));
  });

  group('opening', () {
    test('keeps data after closing', () async {
      await createAppDatabase();
      await use(AppDatabase(await open()), (database) async {
        final account = await database.select(database.accounts).getSingle();
        expect(account.serverUrl, 'https://docs.example.com');
        expect(await database.setting('theme'), 'dark');
      });
    });

    test('a setting can be changed and deleted', () async {
      await use(AppDatabase(await open()), (database) async {
        await database.setSetting('theme', 'dark');
        await database.setSetting('theme', 'light');
        expect(await database.setting('theme'), 'light');
        await database.setSetting('theme', null);
        expect(await database.setting('theme'), isNull);
      });
    });

    test('writes nothing that can be read without the key', () async {
      await createAppDatabase();
      final content = latin1.decode(file.readAsBytesSync());
      expect(content, isNot(contains('SQLite format 3')));
      expect(content, isNot(contains('docs.example.com')));
    });

    test('refuses another key, and keeps the file', () async {
      await createAppDatabase();
      final before = file.readAsBytesSync();
      await expectLater(
        open(withKey: newDatabaseKey()),
        throwsA(isA<DatabaseUnreadableException>()),
      );
      expect(file.readAsBytesSync(), before);
    });

    test('refuses a damaged file, and keeps it', () async {
      await createAppDatabase();
      final damaged = file.readAsBytesSync()..fillRange(0, 200, 7);
      file.writeAsBytesSync(damaged);
      await expectLater(open(), throwsA(isA<DatabaseUnreadableException>()));
      expect(file.readAsBytesSync(), damaged);
    });

    test('refuses a malformed key', () async {
      await expectLater(
        open(withKey: '"; DROP TABLE x'),
        throwsA(isA<DatabaseUnreadableException>()),
      );
    });

    test('an error does not contain the key or the path', () async {
      await createAppDatabase();
      final other = newDatabaseKey();
      await expectLater(
        open(withKey: other),
        throwsA(
          predicate(
            (error) =>
                !'$error'.contains(other) && !'$error'.contains('test.db'),
          ),
        ),
      );
    });
  });

  group('migrating', () {
    test('keeps the data', () async {
      await createAppDatabase();
      await use(_AppDatabaseV2(await open(version: 2)), (database) async {
        final row = await database
            .customSelect('SELECT server_url, note FROM accounts')
            .getSingle();
        expect(row.data, {
          'server_url': 'https://docs.example.com',
          'note': null,
        });
        expect(await database.setting('theme'), 'dark');
      });
      expect(userVersion(), 2);
    });

    test('rolls back when it fails', () async {
      await createAppDatabase();
      await expectLater(
        use(
          _AppDatabaseV2(await open(version: 2), fail: true),
          (database) => database.setting('theme'),
        ),
        throwsA(predicate((error) => '$error'.contains('broken migration'))),
      );
      expect(userVersion(), 1);
      await use(AppDatabase(await open()), (database) async {
        expect(await database.setting('theme'), 'dark');
        final columns = await database
            .customSelect('PRAGMA table_info(accounts)')
            .get();
        expect(columns.map((row) => row.data['name']), isNot(contains('note')));
      });
    });

    test('fails without a step, and keeps the data', () async {
      await createAppDatabase();
      await expectLater(
        use(
          _AppDatabaseWithoutStep(await open(version: 2)),
          (database) => database.setting('theme'),
        ),
        throwsA(predicate((error) => '$error'.contains('No migration to 2'))),
      );
      expect(userVersion(), 1);
    });

    test('refuses a newer schema, and changes nothing', () async {
      await createAppDatabase();
      await use(
        _AppDatabaseV2(await open(version: 2)),
        (database) => database.setting('theme'),
      );
      await expectLater(open(), throwsA(isA<DatabaseTooNewException>()));
      expect(userVersion(), 2);
    });
  });

  group('an account database', () {
    for (final version in [1, 2, 3, 4, 5, 6, 7]) {
      test('keeps its data when it migrates from version $version', () async {
        file.parent.createSync(recursive: true);
        final raw = sqlite3.open(file.path)
          ..execute('PRAGMA key = "x\'$key\'"')
          ..execute(
            File('drift_schemas/account_v$version.sql').readAsStringSync(),
          )
          ..execute("INSERT INTO owners VALUES ('a')")
          ..execute("INSERT INTO settings VALUES ('sort', 'title')");
        if (version >= 2) {
          raw.execute(
            "INSERT INTO cached_files VALUES ('thumb', 7, "
            "'2026-01-15T00:00:00.000Z', '2026-01-16T00:00:00.000Z', 'x')",
          );
        }
        if (version >= 3 && version < 6) {
          raw.execute("INSERT INTO correspondents VALUES (3, 'x', 1, NULL)");
        }
        if (version == 4) {
          raw.execute("INSERT INTO tags VALUES (5, 'Tax', 4278190080)");
        }
        if (version == 5) {
          raw.execute("INSERT INTO tags VALUES (5, 'Tax', 4278190080, 2)");
        }
        if (version >= 6) {
          raw
            ..execute("INSERT INTO correspondents VALUES (3, 'x', 1, NULL, 9)")
            ..execute("INSERT INTO tags VALUES (5, 'Tax', 4278190080, 2, 9)")
            ..execute(
              "INSERT INTO documents VALUES (7, 'Bill', '2026-01-15', 1, 2, "
              "3, 4, ',5,', 9)",
            );
        }
        if (version >= 7) {
          raw.execute(
            "INSERT INTO saved_views VALUES (12, 0, '{}', 4, ',7,', 9)",
          );
        }
        raw
          ..userVersion = version
          ..close();

        await use(AccountDatabase(await openAccount(), accountId: 'a'), (
          database,
        ) async {
          expect(await database.setting('sort'), 'title');
          expect(
            await database.select(database.cachedFiles).get(),
            hasLength(version >= 2 ? 1 : 0),
          );
          final correspondents = await database
              .customSelect(
                'SELECT id, name, document_count, last_document, retrieved '
                'FROM correspondents',
              )
              .get();
          expect(
            [for (final row in correspondents) row.data.values.toList()],
            [
              // Saved at no known time, so that any answer replaces it.
              if (version >= 3 && version < 6) [3, 'x', 1, null, 0],
              if (version >= 6) [3, 'x', 1, null, 9],
            ],
          );
          final tags = await database
              .customSelect(
                'SELECT id, name, color, document_count, retrieved FROM tags',
              )
              .get();
          expect(
            [for (final row in tags) row.data.values.toList()],
            [
              if (version == 4) [5, 'Tax', 4278190080, null, 0],
              if (version == 5) [5, 'Tax', 4278190080, 2, 0],
              if (version >= 6) [5, 'Tax', 4278190080, 2, 9],
            ],
          );
          final documents = await database
              .customSelect(
                'SELECT id, title, created, added, modified, correspondent, '
                'document_type, tags, storage_path, custom_fields, retrieved '
                'FROM documents',
              )
              .get();
          expect(
            [for (final row in documents) row.data.values.toList()],
            [
              if (version >= 6)
                [7, 'Bill', '2026-01-15', 1, 2, 3, 4, ',5,', null, null, 9],
            ],
          );
          final views = await database.select(database.savedViews).get();
          expect(
            [for (final row in views) (row.id, row.documents)],
            [if (version >= 7) (12, ',7,')],
          );
          expect(await database.select(database.documentTypes).get(), isEmpty);
        });
        expect(userVersion(), AccountDatabase.currentVersion);
      });
    }

    test('belongs to its account', () async {
      await use(
        AccountDatabase(await openAccount(), accountId: 'a'),
        (database) => database.setSetting('sort', 'title'),
      );
      await use(
        AccountDatabase(await openAccount(), accountId: 'a'),
        (database) async => expect(await database.setting('sort'), 'title'),
      );
    });

    test('does not open for another, even with its key', () async {
      await use(
        AccountDatabase(await openAccount(), accountId: 'a'),
        (database) => database.setSetting('sort', 'title'),
      );
      await expectLater(
        use(
          AccountDatabase(await openAccount(), accountId: 'b'),
          (database) => database.setting('sort'),
        ),
        throwsA(isA<WrongDatabaseOwnerException>()),
      );
    });
  });
}
