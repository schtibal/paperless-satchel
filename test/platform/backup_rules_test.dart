import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _main = 'android/app/src/main';

/// Every place Android can back up from.
const _domains = {
  'root',
  'file',
  'database',
  'sharedpref',
  'external',
  'device_root',
  'device_file',
  'device_database',
  'device_sharedpref',
};

final _exclude = RegExp(r'<exclude\s+domain="(\w+)"\s+path="\."\s*/>');

String _read(String path) => File('$_main/$path').readAsStringSync();

/// The domains that [xml] excludes completely.
Set<String> _excluded(String xml) => {
  for (final match in _exclude.allMatches(xml)) match[1]!,
};

/// What is inside the element [name] of [xml].
String _section(String xml, String name) {
  final match = RegExp('<$name>(.*?)</$name>', dotAll: true).firstMatch(xml);
  expect(match, isNotNull, reason: 'There is no <$name>');
  return match![1]!;
}

void main() {
  test('a partial exclusion does not count', () {
    expect(_excluded('<exclude domain="file" path="cache"/>'), isEmpty);
  });

  test('the manifest turns backup off and names the rules', () {
    final manifest = _read('AndroidManifest.xml');
    expect(manifest, contains('android:allowBackup="false"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
    expect(
      manifest,
      contains('android:fullBackupContent="@xml/full_backup_content"'),
    );
  });

  for (final section in ['cloud-backup', 'device-transfer']) {
    test('$section excludes everything on Android 12 and later', () {
      final rules = _read('res/xml/data_extraction_rules.xml');
      expect(_excluded(_section(rules, section)), _domains);
      expect(rules, isNot(contains('<include')));
    });
  }

  test('backup excludes everything before Android 12', () {
    final rules = _read('res/xml/full_backup_content.xml');
    expect(_excluded(_section(rules, 'full-backup-content')), _domains);
    expect(rules, isNot(contains('<include')));
  });
}
