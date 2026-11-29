import 'dart:io';

import 'package:drift/drift.dart' show GeneratedDatabase;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/app_database.dart';

/// Compares each database with the schemas saved in drift_schemas/, one file
/// for each version. Never edit the file of a released version. After raising
/// a version, save the text that the failing test shows as a new file.
void main() {
  for (final (name, version, create) in [
    ('app', AppDatabase.currentVersion, AppDatabase.new),
    (
      'account',
      AccountDatabase.currentVersion,
      (NativeDatabase executor) => AccountDatabase(executor, accountId: 'a'),
    ),
  ]) {
    String saved(int version) =>
        File('drift_schemas/${name}_v$version.sql').readAsStringSync();

    test('the $name database has the saved schema of its version', () async {
      final schema = await _schema(create(NativeDatabase.memory()));
      expect(schema, _lines(saved(version)));
    });

    for (var old = 1; old < version; old++) {
      test('the $name database migrates from version $old', () async {
        final raw = sqlite3.openInMemory()
          ..execute(saved(old))
          ..userVersion = old;
        if (name == 'account') raw.execute("INSERT INTO owners VALUES ('a')");
        final schema = await _schema(create(NativeDatabase.opened(raw)));
        expect(schema, _lines(saved(version)));
      });
    }
  }
}

String _lines(String text) => text.replaceAll('\r\n', '\n').trim();

Future<String> _schema(GeneratedDatabase database) async {
  try {
    final rows = await database
        .customSelect(
          'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL ORDER BY name',
        )
        .get();
    return [for (final row in rows) '${row.data['sql']};'].join('\n');
  } finally {
    await database.close();
  }
}
