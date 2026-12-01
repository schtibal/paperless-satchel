import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

final appPrivacyProvider = Provider<AppPrivacy>((ref) => const AppPrivacy());

/// Keeps the content of the app out of the app switcher of Android.
class AppPrivacy {
  const AppPrivacy();

  static const channel = MethodChannel('io.github.schtibal.satchel/privacy');

  /// Whether the app shares the screen with another one, so that it can be out
  /// of focus and still be read.
  Future<bool> sharesScreen() async {
    try {
      return await channel.invokeMethod<bool>('sharesScreen') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> hideContent(bool hide) async {
    try {
      await channel.invokeMethod<void>('hideContent', hide);
    } on MissingPluginException {
      // Only Android needs it.
    } on PlatformException {
      // The app covers itself as well.
    }
  }
}
