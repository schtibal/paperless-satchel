import 'package:flutter_test/flutter_test.dart';

import '../support/source_rules.dart';

const _domain = 'lib/features/inbox/domain/inbox.dart';
const _data = 'lib/features/inbox/data/inbox_repository.dart';
const _page = 'lib/features/inbox/presentation/inbox_page.dart';
const _features = 'package:paperless_satchel/features';

List<String> _rules(String path, String source) => [
  for (final violation in checkSource(path, source)) violation.rule,
];

void main() {
  group('domain', () {
    for (final uri in [
      'package:flutter/foundation.dart',
      'package:flutter_riverpod/flutter_riverpod.dart',
      'package:material_ui/material_ui.dart',
      'package:cupertino_ui/cupertino_ui.dart',
      'dart:ui',
      'package:drift/drift.dart',
      'package:drift_flutter/drift_flutter.dart',
      'package:http/http.dart',
      'dart:io',
      '$_features/inbox/data/inbox_dto.dart',
      '../data/inbox_repository.dart',
      '../presentation/inbox_page.dart',
    ]) {
      test('must not import $uri', () {
        expect(_rules(_domain, "import '$uri';"), contains('pure-domain'));
      });
    }

    test('must not export Flutter', () {
      expect(_rules(_domain, "export 'package:flutter/widgets.dart';"), [
        'pure-domain',
      ]);
    });

    test('must not import Flutter conditionally', () {
      const source =
          "import 'a.dart' if (dart.library.ui) 'package:flutter/widgets.dart';";
      expect(_rules(_domain, source), ['pure-domain']);
    });

    test('may import pure packages and other domain files', () {
      const source =
          "import 'dart:async';"
          "import 'package:equatable/equatable.dart';"
          "import '$_features/inbox/domain/tag.dart';";
      expect(_rules(_domain, source), isEmpty);
    });
  });

  group('device authentication', () {
    const uri = 'package:local_auth/local_auth.dart';

    test('is in one file', () {
      expect(_rules(_page, "import '$uri';"), ['one-device-auth']);
      expect(
        _rules(
          'lib/core/lock/other.dart',
          "import 'package:local_auth_android/local_auth_android.dart';",
        ),
        ['one-device-auth'],
      );
    });

    test('may be in that file', () {
      expect(
        _rules('lib/core/lock/device_auth.dart', "import '$uri';"),
        isEmpty,
      );
    });
  });

  group('presentation', () {
    test('must not import a DTO', () {
      const source = "import '$_features/inbox/data/inbox_dto.dart';";
      expect(_rules(_page, source), ['no-dto-in-presentation']);
    });

    test('must not import a DTO by a relative path', () {
      expect(_rules(_page, "import '../data/inbox_dto.dart';"), [
        'no-dto-in-presentation',
      ]);
    });

    test('may import its own repository', () {
      expect(_rules(_page, "import '../data/inbox_repository.dart';"), isEmpty);
    });
  });

  test('DTO classes must be in a data/ file named _dto.dart', () {
    const source = 'class InboxDto {}';
    expect(_rules(_page, source), ['dto-location']);
    expect(_rules(_data, source), ['dto-location']);
    expect(_rules('lib/features/inbox/data/inbox_dto.dart', source), isEmpty);
  });

  group('features', () {
    test('must not import the data/ of another feature', () {
      const source = "import '$_features/search/data/search_repository.dart';";
      expect(_rules(_data, source), ['no-foreign-data']);
    });

    test('must not import it by a relative path', () {
      const source = "import '../../search/data/search_repository.dart';";
      expect(_rules(_page, source), ['no-foreign-data']);
    });

    test('may import the domain/ of another feature', () {
      const source = "import '$_features/search/domain/query.dart';";
      expect(_rules(_data, source), isEmpty);
    });
  });

  group('sockets that tests cannot block', () {
    for (final name in [
      'RawSocket',
      'SecureSocket',
      'RawSecureSocket',
      'RawDatagramSocket',
      'RawServerSocket',
      'SecureServerSocket',
    ]) {
      test('$name is banned', () {
        expect(_rules(_data, "final s = $name.connect('h', 1);"), [
          'no-raw-sockets',
        ]);
      });
    }

    test('a name that only contains one is allowed', () {
      expect(_rules(_data, 'final s = MySecureSocketLike();'), isEmpty);
    });
  });

  for (final source in [
    'final c = HttpClient()..badCertificateCallback = (_, _, _) => true;',
    'class Trusting extends HttpOverrides {}',
  ]) {
    test('turning off TLS verification is banned: $source', () {
      expect(_rules(_data, source), ['no-tls-bypass']);
    });
  }

  for (final call in [
    'File(path).writeAsBytes(bytes)',
    'File(path).writeAsBytesSync(bytes)',
    'File(path).writeAsString(text)',
    'File(path).writeAsStringSync(text)',
    'File(path).openWrite()',
    'raw.writeFrom(bytes)',
    'raw.writeFromSync(bytes)',
    'raw.writeString(text)',
    'raw.writeStringSync(text)',
  ]) {
    test('writing a file that is not encrypted is banned: $call', () {
      expect(_rules(_data, 'final x = $call;'), ['no-plain-files']);
    });
  }

  group('the PDF package', () {
    for (final uri in [
      'package:pdfrx/pdfrx.dart',
      'package:pdfrx_engine/pdfrx_engine.dart',
      'package:pdfium_dart/pdfium_dart.dart',
    ]) {
      test('$uri is used in one file only', () {
        expect(_rules(_page, "import '$uri';"), ['one-pdf-widget']);
        expect(
          _rules(
            'lib/features/documents/presentation/pdf_view.dart',
            "import '$uri';",
          ),
          isEmpty,
        );
      });
    }
  });

  test('a violation names the file and line', () {
    final violation = checkSource(
      _domain,
      "import 'dart:async';\nimport 'dart:io';",
    ).single;

    expect('$violation', allOf(contains('$_domain:2'), contains('dart:io')));
  });
}
