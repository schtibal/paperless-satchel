import 'package:paperless_satchel/core/storage/secret_store.dart';

/// Keeps secrets in memory. Keep one between "restarts" of a test.
class FakeSecretStore implements SecretStore {
  final values = <String, String>{};

  /// Every change, in order, such as "write token.1".
  final changes = <String>[];

  /// When it returns true for a change or a read, that fails.
  bool Function(String operation)? failWhen;

  void _check(String operation) {
    if (failWhen?.call(operation) ?? false) {
      throw const SecretStoreException('fake');
    }
  }

  @override
  Future<String?> read(String name) async {
    _check('read $name');
    return values[name];
  }

  @override
  Future<void> write(String name, String value) async {
    _check('write $name');
    changes.add('write $name');
    values[name] = value;
  }

  @override
  Future<void> delete(String name) async {
    _check('delete $name');
    changes.add('delete $name');
    values.remove(name);
  }

  @override
  Future<Set<String>> names() async {
    _check('names');
    return values.keys.toSet();
  }
}
