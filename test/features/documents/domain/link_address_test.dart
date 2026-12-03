import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/domain/link_address.dart';

LinkAddress _of(String address) => LinkAddress.of(Uri.parse(address));

void main() {
  group('a web address', () {
    test('shows the site on its own, and the rest below', () {
      expect(
        _of('https://docs.example.com/a/b?c=d&e=f#g'),
        const LinkAddress(
          kind: LinkKind.web,
          site: 'docs.example.com',
          rest: '/a/b?c=d&e=f#g',
          encrypted: true,
        ),
      );
    });

    test('says when it is not encrypted', () {
      final address = _of('http://example.com/');
      expect(address.encrypted, isFalse);
      expect(address.kind, LinkKind.web);
    });

    test('keeps a port with the site', () {
      expect(_of('https://example.com:8443/x').site, 'example.com:8443');
    });

    test('never shows a name before the site as the site', () {
      final address = _of('https://bank.example@other.example/login');
      expect(address.site, 'other.example');
      expect(address.userInfo, 'bank.example');
      expect(address.rest, '/login');
    });

    test('shows letters of other scripts in their encoded form', () {
      // A Cyrillic "а" in place of the Latin one.
      expect(_of('https://pаypal.example/').site, 'xn--pypal-4ve.example');
      expect(_of('https://bücher.example/').site, 'xn--bcher-kva.example');
    });

    test('makes invisible and direction-changing characters visible', () {
      final address = Uri(
        scheme: 'https',
        host: 'example.com',
        path: '/a\u202Etxt.exe',
      );
      expect(LinkAddress.of(address).rest, contains('<U+202E>'));
    });

    test('scheme and host in capitals are the same', () {
      final address = _of('HTTPS://EXAMPLE.COM/A');
      expect(address.kind, LinkKind.web);
      expect(address.site, 'example.com');
      expect(address.rest, '/A');
    });
  });

  group('a mail address', () {
    test('shows the address, and what it fills in', () {
      expect(
        _of('mailto:office@example.com?subject=Bill%20123&body=Hello'),
        const LinkAddress(
          kind: LinkKind.mail,
          site: 'office@example.com',
          subject: 'Bill 123',
          body: 'Hello',
        ),
      );
    });
  });

  test('a phone number is shown as it is', () {
    expect(
      _of('tel:+41-44-555-0100'),
      const LinkAddress(kind: LinkKind.phone, site: '+41-44-555-0100'),
    );
  });

  test('other schemes are refused', () {
    for (final address in [
      'file:///etc/passwd',
      'javascript:alert(1)',
      'intent://scan/#Intent;scheme=zxing;end',
      'ftp://example.com/',
      'content://media/1',
    ]) {
      expect(_of(address).kind, LinkKind.refused, reason: address);
    }
  });

  test('a web address without a site is refused', () {
    expect(_of('https:///path').kind, LinkKind.refused);
  });

  group('visible', () {
    test('marks invisible and direction-changing characters', () {
      expect(
        visible('a\u200Bb\u202Ec\u2066d\uFEFFe'),
        'a<U+200B>b<U+202E>c<U+2066>d<U+FEFF>e',
      );
      expect(visible('plain text, ü'), 'plain text, ü');
    });
  });

  group('the ASCII form of a host', () {
    test('as in RFC 3492', () {
      expect(asciiHost('münchen.example'), 'xn--mnchen-3ya.example');
      expect(asciiHost('例え.テスト'), 'xn--r8jz45g.xn--zckzah');
      expect(asciiHost('example.com'), 'example.com');
    });
  });
}
