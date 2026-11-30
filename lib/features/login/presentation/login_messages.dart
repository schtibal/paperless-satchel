import 'dart:math';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/login/data/login_service.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// What to tell the user about [error], or null when there is nothing to tell.
String? loginMessage(AppLocalizations l10n, Exception error) => switch (error) {
  final ApiException error => _apiMessage(l10n, error),
  AccountNotStoredException() => l10n.loginErrorNotStored,
  _ => l10n.loginErrorUnexpected,
};

String? _apiMessage(AppLocalizations l10n, ApiException error) =>
    switch (error) {
      NoConnectionException() => l10n.loginErrorNoConnection,
      RequestTimeoutException() => l10n.loginErrorTimeout,
      UntrustedCertificateException() => l10n.loginErrorCertificate,
      NotPaperlessException() ||
      NotFoundException() => l10n.loginErrorNotPaperless,
      UnsupportedVersionException() => l10n.loginErrorVersion,
      WrongLoginException() => l10n.loginErrorWrong,
      TooManyRequestsException(wait: null) => l10n.loginErrorLimitUnknown,
      TooManyRequestsException(:final wait?) => l10n.loginErrorLimit(
        max(1, wait.inSeconds),
      ),
      ServerErrorException() => l10n.loginErrorServer,
      NoPermissionException() ||
      TokenRefusedException() ||
      UnexpectedAnswerException() => l10n.loginErrorUnexpected,
      RequestCancelledException() => null,
    };
