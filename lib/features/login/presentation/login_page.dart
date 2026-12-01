import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_switch.dart';
import 'package:paperless_satchel/features/login/presentation/login_form.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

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
        children: [
          if (account != null) ListTile(title: Text(l10n.loginAgain)),
          // Nothing that was typed for one account is kept for another.
          LoginForm(key: ValueKey(account?.id), account: account),
          const LockSwitch(),
        ],
      ),
    );
  }
}
