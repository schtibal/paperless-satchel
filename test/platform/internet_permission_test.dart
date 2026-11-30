import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // Without it, requests work in debug and profile builds only.
  test('release builds for Android may use the network', () {
    expect(
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
      contains('"android.permission.INTERNET"'),
    );
  });
}
