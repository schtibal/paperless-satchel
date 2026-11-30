import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Has no form yet.
class LoginPage extends ConsumerWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(startNotifierProvider);
    final account = state is LoginNeeded ? state.account : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.loginTitle),
        actions: const [AccountMenuButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          if (account != null) ...[
            ListTile(title: Text(l10n.loginAgain)),
            ListTile(
              title: Text(l10n.serverLabel),
              subtitle: Text(account.serverUrl.toString()),
            ),
            ListTile(
              title: Text(l10n.usernameLabel),
              subtitle: Text(account.username),
            ),
          ],
          ListTile(title: Text(l10n.loginPlaceholder)),
        ],
      ),
    );
  }
}
