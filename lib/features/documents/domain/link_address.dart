import 'package:equatable/equatable.dart';

/// What a link in a PDF leads to.
sealed class PdfLinkTarget extends Equatable {
  const PdfLinkTarget();
}

/// A page of the same document, counted from 1.
class PageTarget extends PdfLinkTarget {
  const PageTarget(this.page);

  final int page;

  @override
  List<Object?> get props => [page];
}

/// An address outside the document.
class AddressTarget extends PdfLinkTarget {
  const AddressTarget(this.address);

  final Uri address;

  @override
  List<Object?> get props => [address];

  // Addresses stay out of logs.
  @override
  bool get stringify => false;
}

/// What kind of address a link has.
enum LinkKind { web, mail, phone, refused }

/// An address as the dialog shows it before it is opened: what cannot mislead.
class LinkAddress extends Equatable {
  const LinkAddress({
    required this.kind,
    this.site = '',
    this.rest = '',
    this.userInfo,
    this.encrypted = false,
    this.subject,
    this.body,
  });

  /// Reads [address]. Unknown schemes are [LinkKind.refused].
  factory LinkAddress.of(Uri address) {
    String decoded(String text) {
      try {
        return visible(Uri.decodeFull(text));
      } on ArgumentError {
        return visible(text);
      }
    }

    switch (address.scheme.toLowerCase()) {
      case 'http' || 'https' when address.host.isNotEmpty:
        final host = asciiHost(Uri.decodeComponent(address.host).toLowerCase());
        return LinkAddress(
          kind: LinkKind.web,
          site: address.hasPort ? '$host:${address.port}' : host,
          rest: decoded(
            [
              address.path,
              if (address.hasQuery) '?${address.query}',
              if (address.hasFragment) '#${address.fragment}',
            ].join(),
          ),
          userInfo: address.userInfo.isEmpty ? null : decoded(address.userInfo),
          encrypted: address.scheme.toLowerCase() == 'https',
        );
      case 'mailto':
        final query = address.hasQuery
            ? address.queryParameters
            : const <String, String>{};
        return LinkAddress(
          kind: LinkKind.mail,
          site: decoded(address.path),
          subject: switch (query['subject']) {
            final String subject => visible(subject),
            _ => null,
          },
          body: switch (query['body']) {
            final String body => visible(body),
            _ => null,
          },
        );
      case 'tel':
        return LinkAddress(kind: LinkKind.phone, site: decoded(address.path));
      default:
        return const LinkAddress(kind: LinkKind.refused);
    }
  }

  final LinkKind kind;

  /// The site with its port, letters of other scripts encoded. The addresses
  /// of a mail, or the number of a phone.
  final String site;

  /// What follows the site: path, query and fragment.
  final String rest;

  /// A name or password before the site, which can make it look like another.
  final String? userInfo;

  /// Whether a web address uses https.
  final bool encrypted;

  /// What a mail link fills in.
  final String? subject;
  final String? body;

  @override
  List<Object?> get props => [
    kind,
    site,
    rest,
    userInfo,
    encrypted,
    subject,
    body,
  ];

  @override
  bool get stringify => false;
}

/// [text] with invisible and direction-changing characters made visible, as
/// their code, such as `<U+202E>`.
String visible(String text) => String.fromCharCodes([
  for (final rune in text.runes)
    if (_hidden(rune))
      ...'<U+${rune.toRadixString(16).toUpperCase().padLeft(4, '0')}>'.runes
    else
      rune,
]);

/// Characters that show nothing, or change the direction of what follows.
bool _hidden(int rune) =>
    rune == 0x00AD ||
    rune == 0x034F ||
    rune == 0x061C ||
    rune == 0x115F ||
    rune == 0x1160 ||
    rune == 0x17B4 ||
    rune == 0x17B5 ||
    rune == 0x180E ||
    (rune >= 0x200B && rune <= 0x200F) ||
    (rune >= 0x202A && rune <= 0x202E) ||
    (rune >= 0x2060 && rune <= 0x206F) ||
    rune == 0x3164 ||
    rune == 0xFEFF ||
    rune == 0xFFA0 ||
    (rune >= 0xFFF9 && rune <= 0xFFFB) ||
    (rune >= 0xE0000 && rune <= 0xE007F);

/// The ASCII form of a host name, with each label of other scripts in
/// Punycode (`xn--`), as in RFC 3492.
String asciiHost(String host) => host
    .split('.')
    .map(
      (label) => label.runes.every((rune) => rune < 0x80)
          ? label
          : 'xn--${_punycode(label.toLowerCase())}',
    )
    .join('.');

// The parameters of Punycode, RFC 3492 section 5.
const _base = 36;
const _tMin = 1;
const _tMax = 26;
const _skew = 38;
const _damp = 700;
const _initialBias = 72;
const _initialN = 128;

/// [label] in Punycode, without the `xn--` before it.
String _punycode(String label) {
  final input = label.runes.toList();
  final output = StringBuffer()
    ..writeAll([
      for (final rune in input)
        if (rune < 0x80) String.fromCharCode(rune),
    ]);
  final basic = output.length;
  var handled = basic;
  if (basic > 0) output.write('-');

  var n = _initialN;
  var delta = 0;
  var bias = _initialBias;
  while (handled < input.length) {
    final m = input.where((rune) => rune >= n).reduce((a, b) => a < b ? a : b);
    delta += (m - n) * (handled + 1);
    n = m;
    for (final rune in input) {
      if (rune < n) delta++;
      if (rune != n) continue;
      var q = delta;
      for (var k = _base; ; k += _base) {
        final t = k <= bias ? _tMin : (k >= bias + _tMax ? _tMax : k - bias);
        if (q < t) break;
        output.write(_digit(t + (q - t) % (_base - t)));
        q = (q - t) ~/ (_base - t);
      }
      output.write(_digit(q));
      bias = _adapt(delta, handled + 1, first: handled == basic);
      delta = 0;
      handled++;
    }
    delta++;
    n++;
  }
  return output.toString();
}

String _digit(int value) =>
    String.fromCharCode(value < 26 ? 0x61 + value : 0x30 + value - 26);

int _adapt(int delta, int points, {required bool first}) {
  var d = first ? delta ~/ _damp : delta ~/ 2;
  d += d ~/ points;
  var k = 0;
  while (d > ((_base - _tMin) * _tMax) ~/ 2) {
    d ~/= _base - _tMin;
    k += _base;
  }
  return k + ((_base - _tMin + 1) * d) ~/ (d + _skew);
}
