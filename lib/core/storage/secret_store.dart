import 'package:flutter/services.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps small secrets, such as tokens and database keys.
///
/// Methods throw a [SecretStoreException] when storage cannot be used.
abstract interface class SecretStore {
  Future<String?> read(String name);
  Future<void> write(String name, String value);
  Future<void> delete(String name);

  /// The names of all secrets.
  Future<Set<String>> names();
}

/// Leaves out the plugin's message and details, which may hold a secret.
class SecretStoreException implements Exception {
  const SecretStoreException(this.code);

  final String code;

  @override
  String toString() => 'SecretStoreException($code)';
}

/// The Android Keystore, the iOS keychain, or what Windows offers.
class DeviceSecretStore implements SecretStore {
  static const _storage = FlutterSecureStorage(
    // By default, one read error deletes everything.
    aOptions: AndroidOptions(resetOnError: false),
    // Uploads may run while the device is locked.
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  @override
  Future<String?> read(String name) =>
      guardSecrets(() => _storage.read(key: name));

  @override
  Future<void> write(String name, String value) =>
      guardSecrets(() => _storage.write(key: name, value: value));

  @override
  Future<void> delete(String name) =>
      guardSecrets(() => _storage.delete(key: name));

  @override
  Future<Set<String>> names() =>
      guardSecrets(() async => (await _storage.readAll()).keys.toSet());
}

/// Replaces what the plugin throws.
Future<T> guardSecrets<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on PlatformException catch (error) {
    throw SecretStoreException(error.code);
  } on MissingPluginException {
    throw const SecretStoreException('missing');
  }
}
