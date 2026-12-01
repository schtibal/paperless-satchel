import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:paperless_satchel/core/storage/encrypted_file.dart';

import '../../support/fake_app_directories.dart';

void main() {
  late Directory folder;
  late File file;
  final key = newFileKey();
  final text = utf8.encode('made-up content that is easy to find ' * 500);

  setUp(() {
    folder = fakeAppDirectories().cache..createSync(recursive: true);
    file = File(p.join(folder.path, 'name'));
  });

  Future<void> write(List<int> bytes, {File? to, String? withKey}) =>
      writeEncryptedFile(to ?? file, key: withKey ?? key, bytes: bytes);

  Future<Uint8List?> read({File? from, String? withKey}) =>
      readEncryptedFile(from ?? file, key: withKey ?? key);

  test('a key is random, and has 256 bits', () {
    expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(newFileKey(), isNot(key));
  });

  for (final size in [0, 1, 3000, 4096, 5 << 20]) {
    test('$size bytes are read as they were written', () async {
      final random = Random(1);
      final bytes = Uint8List.fromList([
        for (var i = 0; i < size; i++) random.nextInt(256),
      ]);
      await write(bytes);
      expect(await read(), bytes);
    });
  }

  test('leaves one file, which holds nothing readable', () async {
    await write(text);
    expect([for (final entry in folder.listSync()) entry.path], [file.path]);
    final stored = latin1.decode(file.readAsBytesSync());
    for (final readable in ['made-up', 'easy to find', 'SQLite', key]) {
      expect(stored, isNot(contains(readable)));
    }
  });

  test('the same content is never stored the same way', () async {
    final other = File(p.join(folder.path, 'other'));
    await write(text);
    await write(text, to: other);
    expect(other.readAsBytesSync(), isNot(file.readAsBytesSync()));
  });

  test('cannot be read with another key', () async {
    await write(text);
    expect(await read(withKey: newFileKey()), isNull);
  });

  test('cannot be read in the place of another', () async {
    final other = File(p.join(folder.path, 'other'));
    await write(text);
    await write([1], to: other);
    other.deleteSync();
    file.renameSync(other.path);
    expect(await read(from: other), isNull);
  });

  test('any change is noticed', () async {
    await write(text);
    final stored = file.readAsBytesSync();
    for (var at = 0; at < stored.length; at += 509) {
      final changed = Uint8List.fromList(stored)..[at] ^= 1;
      file.writeAsBytesSync(changed);
      expect(await read(), isNull, reason: 'byte $at of ${stored.length}');
    }
    file.writeAsBytesSync(stored);
    expect(await read(), text);
  });

  test('a file that was cut off is noticed', () async {
    await write(text);
    final stored = file.readAsBytesSync();
    for (final length in [0, 100, 4096, stored.length - 4096]) {
      file.writeAsBytesSync(stored.sublist(0, length));
      expect(await read(), isNull, reason: '$length of ${stored.length}');
    }
  });

  test('a readable file is not taken for one', () async {
    file.writeAsBytesSync(text);
    expect(await read(), isNull);
    expect(file.readAsBytesSync(), text);
  });

  test('a file that is gone is not there, and not created', () async {
    expect(await read(), isNull);
    expect(file.existsSync(), isFalse);
  });

  test('an error holds no key, path or content', () async {
    final gone = File(p.join(folder.path, 'gone', 'name'));
    await expectLater(
      write(text, to: gone),
      throwsA(
        isA<FileNotEncryptedException>().having(
          (error) => '$error',
          'text',
          allOf(
            isNot(contains(key)),
            isNot(contains('made-up')),
            isNot(contains('gone')),
          ),
        ),
      ),
    );
  });

  test('what is not a key writes nothing', () async {
    await expectLater(
      write(text, withKey: "x'; made up"),
      throwsA(isA<FileNotEncryptedException>()),
    );
    expect(folder.listSync(), isEmpty);
  });

  test('does not replace a file', () async {
    await write(text);
    await expectLater(write([1]), throwsA(isA<FileNotEncryptedException>()));
    expect(await read(), text);
  });

  test('a file can be deleted after reading it', () async {
    await write(text);
    await read();
    file.deleteSync();
    expect(folder.listSync(), isEmpty);
  });
}
