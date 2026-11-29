import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/storage/app_directories.dart';

import '../../support/fake_app_directories.dart';
import '../../support/fake_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMethodChannel channel;

  void run(TargetPlatform platform) {
    channel = FakeMethodChannel('io.github.schtibal.satchel/backup')..install();
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  test('on iOS, the folder is created and excluded from backups', () async {
    run(TargetPlatform.iOS);
    channel.answer('exclude', (_) => null);
    final folder = fakeAppDirectories().databases;
    await keepOutOfBackups(folder);
    expect(folder.existsSync(), isTrue);
    expect(channel.calls.single.arguments, folder.path);
  });

  test('on iOS, a failure is not ignored', () async {
    run(TargetPlatform.iOS);
    channel.answer('exclude', (_) => throw PlatformException(code: 'failed'));
    await expectLater(
      keepOutOfBackups(fakeAppDirectories().databases),
      throwsA(isA<PlatformException>()),
    );
  });

  test('on Android, the manifest is enough', () async {
    run(TargetPlatform.android);
    final folder = fakeAppDirectories().databases;
    await keepOutOfBackups(folder);
    expect(folder.existsSync(), isTrue);
    expect(channel.calls, isEmpty);
  });
}
