import 'package:flutter/foundation.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:paperless_satchel/core/lock/auth_prompts.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/storage/database_opener.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

/// Keeps keys that the system gives out only after an authentication.
///
/// Methods throw a [SecretStoreException] when it fails or is cancelled.
abstract interface class ProtectedKeyStore {
  /// Whether the device can do this.
  Future<bool> isAvailable();

  /// Prompts.
  Future<void> write(String name, String key);

  /// Prompts. Null when there is none, or the system has destroyed it.
  Future<String?> read(String name);

  /// Does not prompt.
  Future<void> delete(String name);
}

/// The Android Keystore, with a key that needs an authentication for each use.
class DeviceProtectedKeyStore implements ProtectedKeyStore {
  DeviceProtectedKeyStore({
    required this._auth,
    required this._prompts,
    required this._texts,
  });

  final DeviceAuth _auth;
  final AuthPrompts _prompts;
  final AuthTexts Function() _texts;

  @override
  Future<bool> isAvailable() async =>
      defaultTargetPlatform == TargetPlatform.android &&
      await _auth.isAvailable();

  @override
  Future<void> write(String name, String key) => _prompts.show(
    () => guardSecrets(() async {
      final storage = _storage();
      await storage.write(key: name, value: key);
      // After some errors, the plugin deletes everything and reports success.
      if (!await storage.containsKey(key: name)) {
        throw const SecretStoreException('not kept');
      }
    }),
  );

  @override
  Future<String?> read(String name) => _prompts.show(
    () => guardSecrets(() async {
      final key = await _storage().read(key: name);
      // Or a text of the plugin, which says that it has deleted everything.
      return key != null && isDatabaseKey(key) ? key : null;
    }),
  );

  @override
  Future<void> delete(String name) =>
      guardSecrets(() => _storage().delete(key: name));

  FlutterSecureStorage _storage() {
    final texts = _texts();
    return FlutterSecureStorage(
      aOptions: AndroidOptions.biometric(
        storageNamespace: 'protected_keys',
        enforceBiometrics: true,
        requireBiometricsPerOperation: true,
        // A key that the system has destroyed must not stay in the way of a new
        // one. What is lost can be downloaded again.
        resetOnError: true,
        migrateOnAlgorithmChange: false,
        biometricPromptTitle: texts.title,
        biometricPromptSubtitle: texts.reason,
        biometricPromptNegativeButton: texts.cancel,
      ),
    );
  }
}
