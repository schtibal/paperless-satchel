import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/lock/auth_texts.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('the texts of the device are there without a page', () {
    expect(deviceAuthTexts(), authTexts(AppLocalizationsEn()));
  });

  test('a language that the app does not have is replaced', () {
    binding.platformDispatcher.localesTestValue = const [Locale('xx')];
    addTearDown(binding.platformDispatcher.clearAllTestValues);
    expect(deviceAuthTexts(), authTexts(AppLocalizationsEn()));
  });
}
