import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What an empty login form starts with.
class LoginPrefill {
  const LoginPrefill({
    this.serverAddress = '',
    this.username = '',
    this.password = '',
  });

  final String serverAddress;
  final String username;
  final String password;

  @override
  String toString() => 'LoginPrefill(hidden)';
}

final loginPrefillProvider = Provider((ref) => const LoginPrefill());
