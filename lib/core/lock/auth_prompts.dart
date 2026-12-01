import 'package:flutter_riverpod/flutter_riverpod.dart';

final authPromptsProvider = Provider<AuthPrompts>((ref) => AuthPrompts());

/// Whether the system asks for an authentication. Its prompt can hide the app,
/// which must not lock it then.
class AuthPrompts {
  int _shown = 0;

  bool get isShown => _shown > 0;

  /// Counts [action] as a prompt until it ends.
  Future<T> show<T>(Future<T> Function() action) async {
    _shown++;
    try {
      return await action();
    } finally {
      _shown--;
    }
  }
}
