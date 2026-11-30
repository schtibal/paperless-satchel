import 'package:equatable/equatable.dart';

/// A user of a paperless-ngx server.
class Account extends Equatable {
  const Account({
    required this.id,
    required this.serverUrl,
    required this.username,
  });

  /// Random, so that file names made from it reveal nothing.
  final String id;

  /// As [normalizeServerUrl] returns it.
  final Uri serverUrl;

  final String username;

  Account copyWith({String? id, Uri? serverUrl, String? username}) {
    return Account(
      id: id ?? this.id,
      serverUrl: serverUrl ?? this.serverUrl,
      username: username ?? this.username,
    );
  }

  @override
  List<Object?> get props => [id, serverUrl, username];

  // The address and username are personal, so they stay out of logs.
  @override
  bool get stringify => false;
}

/// What must never leave secure storage, except to be used.
class AccountSecrets {
  const AccountSecrets({required this.token, required this.databaseKey});

  final String token;
  final String databaseKey;

  @override
  String toString() => 'AccountSecrets(hidden)';
}

/// The one form in which the app keeps the address of a server.
///
/// Throws a [FormatException], which does not repeat the input, because that
/// may contain a password.
Uri normalizeServerUrl(String input) {
  final text = input.trim();
  final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
  if (uri == null || uri.host.isEmpty) {
    throw const FormatException('Not a server address');
  }
  if (uri.scheme != 'https' && uri.scheme != 'http') {
    throw const FormatException('Not an HTTP address');
  }
  // Spaces and such are encoded, and no host has them.
  if (uri.host.contains('%') || uri.port < 1 || uri.port > 65535) {
    throw const FormatException('Not a server address');
  }
  if (uri.userInfo.isNotEmpty) {
    throw const FormatException('A server address must not hold a login');
  }
  return Uri(
    scheme: uri.scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: uri.path.replaceFirst(RegExp(r'/+$'), ''),
  );
}
