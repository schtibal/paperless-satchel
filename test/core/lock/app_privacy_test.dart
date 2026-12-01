import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/lock/app_privacy.dart';

import '../../support/fake_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tells Android', () async {
    final channel = FakeMethodChannel(AppPrivacy.channel.name)
      ..answer('hideContent', (_) => null)
      ..install();
    await const AppPrivacy().hideContent(true);
    await const AppPrivacy().hideContent(false);
    expect([for (final call in channel.calls) call.arguments], [true, false]);
  });

  test('asks Android whether the app shares the screen', () async {
    FakeMethodChannel(AppPrivacy.channel.name)
      ..answer('sharesScreen', (_) => true)
      ..install();
    expect(await const AppPrivacy().sharesScreen(), isTrue);
  });

  test('does nothing on other systems', () async {
    await const AppPrivacy().hideContent(true);
    expect(await const AppPrivacy().sharesScreen(), isFalse);
  });
}
