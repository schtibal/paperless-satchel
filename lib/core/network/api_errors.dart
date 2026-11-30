/// Why a request gave no result.
///
/// These hold no token, password, address, query or answer, so that they can be
/// logged.
sealed class ApiException implements Exception {
  const ApiException();

  @override
  String toString() => '$runtimeType';
}

/// The server cannot be reached.
class NoConnectionException extends ApiException {
  const NoConnectionException();
}

/// There was no complete answer in time.
class RequestTimeoutException extends ApiException {
  const RequestTimeoutException();
}

/// The server's certificate is not one that the device trusts.
class UntrustedCertificateException extends ApiException {
  const UntrustedCertificateException();
}

/// The address is not that of a paperless-ngx server.
class NotPaperlessException extends ApiException {
  const NotPaperlessException();
}

/// The server does not offer the API version that the app uses.
class UnsupportedVersionException extends ApiException {
  const UnsupportedVersionException();
}

/// The server does not accept the username and password.
class WrongLoginException extends ApiException {
  const WrongLoginException();
}

/// The server asks to wait. By default, it only limits logins.
class TooManyRequestsException extends ApiException {
  const TooManyRequestsException(this.wait);

  /// How long to wait, if the server says.
  final Duration? wait;
}

/// The server no longer accepts the token.
class TokenRefusedException extends ApiException {
  const TokenRefusedException();
}

/// The user may not do this.
class NoPermissionException extends ApiException {
  const NoPermissionException();
}

/// It does not exist, or the user may not know that it does.
class NotFoundException extends ApiException {
  const NotFoundException();
}

/// The server, or a proxy in front of it, failed.
class ServerErrorException extends ApiException {
  const ServerErrorException();
}

/// Any other answer, such as a redirect, or content that does not parse.
class UnexpectedAnswerException extends ApiException {
  const UnexpectedAnswerException();
}

/// The file is not of the type that was asked for.
class WrongFileTypeException extends UnexpectedAnswerException {
  const WrongFileTypeException();
}

/// The caller cancelled the request, or the account was logged out.
class RequestCancelledException extends ApiException {
  const RequestCancelledException();
}
