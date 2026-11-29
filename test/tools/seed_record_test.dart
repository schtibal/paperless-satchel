import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/src/seed_record.dart';

void main() {
  final key = 'ab' * 32;

  test('a record survives being written and read', () {
    final record = SeedRecord(version: '3.5.1', secretKey: key);
    final read = SeedRecord.parse(record.text)!;

    expect(read.version, '3.5.1');
    expect(read.secretKey, key);
  });

  test('anything else is not a record', () {
    final text = SeedRecord(version: '3.5.1', secretKey: key).text;
    for (final broken in [
      '',
      'satchel-dev',
      text.substring(0, text.length - 2),
      text.replaceFirst('3.5.1', ''),
      text.replaceFirst(key, 'zz' * 32),
      '$text$text',
    ]) {
      expect(SeedRecord.parse(broken), isNull, reason: broken);
    }
  });

  test('the secret key is not in toString', () {
    final record = SeedRecord(version: '3.5.1', secretKey: key);
    expect('$record', isNot(contains(key)));
  });

  test('the pinned version and the broker image come from Compose', () {
    final pinned = PinnedImages.parse(
      File('tools/paperless/compose.yaml').readAsStringSync(),
    );

    expect(pinned.version, matches(RegExp(r'^\d+\.\d+\.\d+$')));
    expect(pinned.broker, matches(RegExp(r'/valkey:.+@sha256:[0-9a-f]{64}$')));
  });

  test('a Compose file without pinned images is refused', () {
    expect(
      () => PinnedImages.parse('image: ghcr.io/paperless-ngx/paperless-ngx:x'),
      throwsFormatException,
    );
  });
}
