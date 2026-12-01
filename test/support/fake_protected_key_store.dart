import 'package:paperless_satchel/core/storage/protected_key_store.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

/// Keeps keys in memory, as a device that can protect them.
class FakeProtectedKeyStore implements ProtectedKeyStore {
  final values = <String, String>{};

  /// Every prompt, in order, such as "read files.1".
  final prompts = <String>[];

  bool available = true;

  /// When it returns true for an operation, that fails, or the user cancels.
  bool Function(String operation)? failWhen;

  void _check(String operation) {
    if (failWhen?.call(operation) ?? false) {
      throw const SecretStoreException('fake');
    }
  }

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> write(String name, String key) async {
    prompts.add('write $name');
    _check('write $name');
    values[name] = key;
  }

  @override
  Future<String?> read(String name) async {
    prompts.add('read $name');
    _check('read $name');
    return values[name];
  }

  @override
  Future<void> delete(String name) async {
    _check('delete $name');
    values.remove(name);
  }
}
