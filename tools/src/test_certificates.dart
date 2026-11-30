import 'dart:io';

import 'package:path/path.dart' as p;

import 'paperless_server.dart';

/// What [makeCertificates] makes: the authority that tests trust, and a
/// certificate with its key for each case.
final certificateFiles = [
  'authority.pem',
  for (final name in certificateNames) ...['$name.pem', '$name.key'],
];
const certificateNames = [
  'valid',
  'expired',
  'wrong-host',
  'self-signed',
  'other-authority',
];

/// Makes certificates for `localhost` in [folder], with the OpenSSL in the
/// server's image. Only tests trust their authority, and its key is not kept.
Future<void> makeCertificates(PaperlessServer server, Directory folder) async {
  final output = await server.execute(['sh', '-s'], input: _script);
  final files = splitFiles(output);
  for (final name in certificateFiles) {
    final content = files[name];
    if (content == null) throw StateError('There is no $name');
    await File(p.join(folder.path, name)).writeAsString(content);
  }
}

/// The files in [output], where each follows a line with its name.
Map<String, String> splitFiles(String output) => {
  for (final part in output.replaceAll('\r', '').split(_marker).skip(1))
    if (part.indexOf('\n') case final end when end > 0)
      part.substring(0, end): part.substring(end + 1),
};

const _marker = '=== ';

// The dates start yesterday, because clocks differ between WSL and Windows.
const _script =
    '''
set -eu
umask 077
folder=\$(mktemp -d)
trap 'rm -rf "\$folder"' EXIT
cd "\$folder"
day() { date -u -d "\$1 day" +%Y%m%d%H%M%SZ; }
new_key() { openssl ecparam -name prime256v1 -genkey -noout -out "\$1"; }

authority() {
  new_key "\$1.key"
  openssl req -x509 -new -key "\$1.key" -out "\$1.pem" -subj "/CN=Test \$1" \\
    -not_before "\$(day -1)" -not_after "\$(day +2)" \\
    -addext basicConstraints=critical,CA:TRUE \\
    -addext keyUsage=critical,keyCertSign
}

# name, host, authority, first day, last day
certificate() {
  new_key "\$1.key"
  openssl req -new -key "\$1.key" -subj "/CN=\$2" \\
    -addext "subjectAltName=DNS:\$2" -addext extendedKeyUsage=serverAuth |
    openssl x509 -req -CA "\$3.pem" -CAkey "\$3.key" -copy_extensions copy \\
      -not_before "\$(day "\$4")" -not_after "\$(day "\$5")" -out "\$1.pem"
}

make() {
  authority authority
  authority unknown
  certificate valid localhost authority -1 +2
  certificate expired localhost authority -3 -1
  certificate wrong-host other.example authority -1 +2
  certificate other-authority localhost unknown -1 +2
  new_key self-signed.key
  openssl req -x509 -new -key self-signed.key -out self-signed.pem \\
    -subj /CN=localhost -addext subjectAltName=DNS:localhost \\
    -not_before "\$(day -1)" -not_after "\$(day +2)"
}

make >log 2>&1 || { cat log >&2; exit 1; }
rm authority.key unknown.key unknown.pem
for file in *.pem *.key; do
  echo "$_marker\$file"
  cat "\$file"
done
''';
