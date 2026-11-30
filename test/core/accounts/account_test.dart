import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account.dart';

void main() {
  group('normalizeServerUrl', () {
    for (final (input, expected) in [
      ('https://docs.example.com', 'https://docs.example.com'),
      (' https://docs.example.com/ ', 'https://docs.example.com'),
      ('HTTPS://Docs.Example.COM:443', 'https://docs.example.com'),
      ('docs.example.com', 'https://docs.example.com'),
      ('docs.example.com:8443', 'https://docs.example.com:8443'),
      ('https://example.com/paperless//', 'https://example.com/paperless'),
      ('https://example.com/a?b=c#d', 'https://example.com/a'),
      ('http://127.0.0.1:8000', 'http://127.0.0.1:8000'),
    ]) {
      test('turns "$input" into $expected', () {
        expect('${normalizeServerUrl(input)}', expected);
      });
    }

    for (final input in [
      '',
      '   ',
      'ftp://example.com',
      'https://',
      'example.com:0',
      'example.com:65536',
      'example.com:x',
      'my server',
    ]) {
      test('refuses "$input"', () {
        expect(() => normalizeServerUrl(input), throwsFormatException);
      });
    }

    test('refuses a password, without repeating it', () {
      expect(
        () => normalizeServerUrl('https://me:hunter2@example.com'),
        throwsA(
          isA<FormatException>().having(
            (error) => '$error',
            'text',
            isNot(contains('hunter2')),
          ),
        ),
      );
    });
  });

  test('an account can be copied with changes', () {
    final account = Account(
      id: 'a',
      serverUrl: Uri.parse('https://example.com'),
      username: 'user',
    );
    expect(account.copyWith(), account);
    expect(account.copyWith(username: 'other').username, 'other');
    expect(account.copyWith(username: 'other'), isNot(account));
  });

  test('the text of secrets does not contain them', () {
    const secrets = AccountSecrets(token: 'tok', databaseKey: 'dbk');
    expect('$secrets', allOf(isNot(contains('tok')), isNot(contains('dbk'))));
  });
}
