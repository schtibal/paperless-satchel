import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/login/data/login_service.dart';
import 'package:paperless_satchel/features/login/presentation/login_messages.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

final AppLocalizations _l10n = AppLocalizationsEn();

void main() {
  final messages = <Exception, String>{
    const NoConnectionException(): _l10n.loginErrorNoConnection,
    const RequestTimeoutException(): _l10n.loginErrorTimeout,
    const UntrustedCertificateException(): _l10n.loginErrorCertificate,
    const NotPaperlessException(): _l10n.loginErrorNotPaperless,
    const NotFoundException(): _l10n.loginErrorNotPaperless,
    const UnsupportedVersionException(): _l10n.loginErrorVersion,
    const WrongLoginException(): _l10n.loginErrorWrong,
    const TooManyRequestsException(Duration(seconds: 42)): _l10n
        .loginErrorLimit(42),
    const TooManyRequestsException(Duration.zero): _l10n.loginErrorLimit(1),
    const TooManyRequestsException(null): _l10n.loginErrorLimitUnknown,
    const ServerErrorException(): _l10n.loginErrorServer,
    const NoPermissionException(): _l10n.loginErrorUnexpected,
    const TokenRefusedException(): _l10n.loginErrorUnexpected,
    const UnexpectedAnswerException(): _l10n.loginErrorUnexpected,
    const AccountNotStoredException(): _l10n.loginErrorNotStored,
    Exception('private'): _l10n.loginErrorUnexpected,
  };
  for (final MapEntry(key: error, value: message) in messages.entries) {
    test('${error.runtimeType} gets "$message"', () {
      expect(loginMessage(_l10n, error), message);
    });
  }

  test('a cancelled login gets none', () {
    expect(loginMessage(_l10n, const RequestCancelledException()), isNull);
  });

  test('the waiting time is in the text', () {
    expect(_l10n.loginErrorLimit(1), contains('1 second '));
    expect(_l10n.loginErrorLimit(42), contains('42 seconds'));
  });
}
