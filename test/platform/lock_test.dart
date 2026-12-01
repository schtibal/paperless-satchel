import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/lock/app_privacy.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  const main = 'android/app/src/main';

  test('Android may use the fingerprint or face', () {
    expect(
      _read('$main/AndroidManifest.xml'),
      contains('"android.permission.USE_BIOMETRIC"'),
    );
  });

  test('the Android activity can show the prompt', () {
    final activity = _read(
      '$main/kotlin/io/github/schtibal/satchel/MainActivity.kt',
    );
    expect(activity, contains(': FlutterFragmentActivity()'));
    expect(activity, contains('"${AppPrivacy.channel.name}"'));
    expect(activity, contains('"hideContent"'));
    expect(activity, contains('"sharesScreen"'));
  });

  // The prompt crashes with other themes on Android 8 and older.
  for (final folder in ['values', 'values-night']) {
    test('the Android themes in $folder fit the prompt', () {
      final styles = _read('$main/res/$folder/styles.xml');
      final parents = RegExp(r'parent="([^"]+)"').allMatches(styles);
      expect(parents, hasLength(2));
      for (final parent in parents) {
        expect(parent[1], startsWith('Theme.AppCompat.'));
      }
    });
  }

  test('iOS can ask for the face', () {
    expect(
      _read('ios/Runner/Info.plist'),
      contains('<key>NSFaceIDUsageDescription</key>'),
    );
  });
}
