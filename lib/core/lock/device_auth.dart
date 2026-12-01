import 'package:flutter/services.dart';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// How an authentication ended.
enum AuthResult {
  success,

  /// It failed or was cancelled.
  failed,

  /// The device has no screen lock.
  unavailable,
}

/// What the prompt of the system says.
class AuthTexts extends Equatable {
  const AuthTexts({
    required this.title,
    required this.reason,
    required this.cancel,
  });

  final String title;
  final String reason;
  final String cancel;

  @override
  List<Object?> get props => [title, reason, cancel];
}

/// Asks for a face, a fingerprint or the screen lock of the device.
abstract interface class DeviceAuth {
  /// Whether the device has a screen lock.
  Future<bool> isAvailable();

  Future<AuthResult> authenticate(AuthTexts texts);
}

final deviceAuthProvider = Provider<DeviceAuth>((ref) => LocalDeviceAuth());

/// Whether the device has a screen lock.
final deviceAuthAvailableProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(deviceAuthProvider).isAvailable(),
);

class LocalDeviceAuth implements DeviceAuth {
  LocalDeviceAuth([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported();
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<AuthResult> authenticate(AuthTexts texts) async {
    try {
      final passed = await _auth.authenticate(
        localizedReason: texts.reason,
        authMessages: [
          AndroidAuthMessages(
            signInTitle: texts.title,
            signInHint: '',
            cancelButton: texts.cancel,
          ),
        ],
      );
      return passed ? AuthResult.success : AuthResult.failed;
    } on LocalAuthException catch (error) {
      return error.code == LocalAuthExceptionCode.noCredentialsSet
          ? AuthResult.unavailable
          : AuthResult.failed;
    } on PlatformException {
      return AuthResult.failed;
    } on MissingPluginException {
      return AuthResult.failed;
    }
  }
}
