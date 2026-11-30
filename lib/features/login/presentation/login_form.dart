import 'dart:async';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/features/login/data/login_service.dart';
import 'package:paperless_satchel/features/login/presentation/login_messages.dart';
import 'package:paperless_satchel/features/login/presentation/login_prefill.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Logs in to a server.
class LoginForm extends ConsumerStatefulWidget {
  const LoginForm({this.account, this.onDone, super.key});

  /// The account to log in to again.
  final Account? account;

  /// Called after a login.
  final VoidCallback? onDone;

  @override
  ConsumerState<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<LoginForm> {
  final _server = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();

  bool _showPassword = false;

  /// Whether the user tried to send the form, so that gaps are pointed out.
  bool _tried = false;

  /// Cancels the login that runs, if one does.
  Completer<void>? _cancel;

  /// It is too late to cancel.
  bool _storing = false;

  Exception? _error;

  bool get _running => _cancel != null;

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    if (account != null) {
      _server.text = '${account.serverUrl}';
      _username.text = account.username;
    } else {
      final prefill = ref.read(loginPrefillProvider);
      _server.text = prefill.serverAddress;
      _username.text = prefill.username;
      _password.text = prefill.password;
    }
  }

  @override
  void dispose() {
    _stop();
    _password.clear();
    for (final controller in [_server, _username, _password]) {
      controller.dispose();
    }
    super.dispose();
  }

  Uri? get _serverUrl {
    try {
      return normalizeServerUrl(_server.text);
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final serverUrl = _serverUrl;
    final error = _error;
    final message = error == null ? null : loginMessage(l10n, error);

    return AutofillGroup(
      // A login that failed or was cancelled is not offered for saving.
      onDisposeAction: AutofillContextAction.cancel,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            TextField(
              controller: _server,
              enabled: !_running,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              autofillHints: const [AutofillHints.url],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.serverAddressLabel,
                errorText: _tried && serverUrl == null
                    ? l10n.enterServerAddress
                    : null,
                errorMaxLines: 5,
              ),
            ),
            if (serverUrl?.scheme == 'http')
              _Notice(icon: Icons.lock_open, text: l10n.plainHttpWarning),
            TextField(
              controller: _username,
              enabled: !_running,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              autofillHints: const [AutofillHints.username],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.usernameLabel,
                errorText: _tried && _username.text.trim().isEmpty
                    ? l10n.enterUsername
                    : null,
                errorMaxLines: 5,
              ),
            ),
            TextField(
              controller: _password,
              enabled: !_running,
              obscureText: !_showPassword,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: l10n.passwordLabel,
                errorText: _tried && _password.text.isEmpty
                    ? l10n.enterPassword
                    : null,
                errorMaxLines: 5,
                suffixIcon: IconButton(
                  icon: Icon(
                    _showPassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  tooltip: _showPassword
                      ? l10n.hidePassword
                      : l10n.showPassword,
                  onPressed: _running
                      ? null
                      : () => setState(() => _showPassword = !_showPassword),
                ),
              ),
            ),
            if (message != null)
              _Notice(icon: Icons.error_outline, text: message),
            if (_running)
              Wrap(
                spacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CircularProgressIndicator(semanticsLabel: l10n.loggingIn),
                  TextButton(
                    onPressed: _storing ? null : _stop,
                    child: Text(l10n.cancel),
                  ),
                ],
              )
            else
              FilledButton(onPressed: _submit, child: Text(l10n.loginTitle)),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_running) return;
    final serverUrl = _serverUrl;
    final username = _username.text.trim();
    final password = _password.text;
    if (serverUrl == null || username.isEmpty || password.isEmpty) {
      setState(() => _tried = true);
      return;
    }

    final cancel = Completer<void>();
    setState(() {
      _cancel = cancel;
      _storing = false;
      _showPassword = false;
      _error = null;
    });
    Exception? error;
    try {
      await ref
          .read(loginServiceProvider)
          .logIn(
            serverUrl: serverUrl,
            username: username,
            password: password,
            cancel: cancel.future,
            onStoring: _onStoring,
          );
    } on Exception catch (exception) {
      error = exception;
    }
    if (!mounted) return;
    setState(() {
      _cancel = null;
      _error = error;
    });
    if (error == null) {
      _password.clear();
      widget.onDone?.call();
    }
  }

  void _stop() {
    final cancel = _cancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  /// The server accepted the login.
  void _onStoring() {
    if (!mounted) return;
    // Here, because the form may be gone once the account is stored.
    TextInput.finishAutofillContext();
    setState(() => _storing = true);
  }
}

/// Something the user should know, which is read out when it appears.
class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;

    return Row(
      spacing: 12,
      children: [
        Icon(icon, color: color),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(text, style: TextStyle(color: color)),
          ),
        ),
      ],
    );
  }
}
