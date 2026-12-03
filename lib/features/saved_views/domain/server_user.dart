import 'package:equatable/equatable.dart';

/// Who is logged in, as the user settings of the server say.
class ServerUser extends Equatable {
  const ServerUser({this.displayName, this.permissions});

  /// Reads the answer of `/api/ui_settings/`. What is missing or not
  /// understood is not known.
  factory ServerUser.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const ServerUser();
    String? name(Object? text) =>
        text is String && text.trim().isNotEmpty ? text.trim() : null;
    final user = json['user'];
    return ServerUser(
      displayName: user is Map<String, Object?>
          ? name(user['first_name']) ?? name(user['username'])
          : null,
      permissions: switch (json['permissions']) {
        final List<Object?> list => {...list.whereType<String>()},
        _ => null,
      },
    );
  }

  /// The first name, or the username if there is none. Null if neither.
  final String? displayName;

  /// Such as `view_tag`. Null if not known, when all are assumed.
  final Set<String>? permissions;

  /// Whether the user has [permission], or it is not known.
  bool may(String permission) => permissions?.contains(permission) ?? true;

  @override
  List<Object?> get props => [displayName, permissions];

  // Names are personal.
  @override
  bool get stringify => false;
}
