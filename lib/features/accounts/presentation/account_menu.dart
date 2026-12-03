import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/accounts/presentation/remove_account_dialog.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Opens the list of accounts. Not there when there are none.
class AccountMenuButton extends ConsumerWidget {
  const AccountMenuButton({this.onPressed, super.key});

  /// Replaces opening the list, for an owner that has to close first.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsNotifierProvider).value?.accounts;
    if (accounts == null || accounts.isEmpty) return const SizedBox.shrink();

    return IconButton(
      icon: const Icon(Icons.account_circle_outlined),
      tooltip: AppLocalizations.of(context).accounts,
      onPressed: onPressed ?? () => showAccountList(context),
    );
  }
}

/// Opens the list of accounts from [context].
void showAccountList(BuildContext context) => unawaited(
  showModalBottomSheet<void>(
    context: context,
    // The router closes what is there when the account changes.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const AccountList(),
  ),
);

/// The accounts, and what can be done with them.
class AccountList extends ConsumerStatefulWidget {
  const AccountList({super.key});

  @override
  ConsumerState<AccountList> createState() => _AccountListState();
}

class _AccountListState extends ConsumerState<AccountList> {
  bool _busy = false;
  bool _failed = false;

  AccountsNotifier get _accounts => ref.read(accountsNotifierProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(accountsNotifierProvider).value;
    final canKeepFiles = ref.watch(keepFilesAvailableProvider).value ?? false;
    final addPath = switch (ref.watch(startNotifierProvider)) {
      LoggedIn(:final account) =>
        '${AppPaths.home(account.id)}/${AppPaths.addAccount}',
      LoginNeeded() => '${AppPaths.login}/${AppPaths.addAccount}',
      StartLoading() || StorageFailed() => null,
    };

    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.only(
        top: 8,
        bottom: 8 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        ListTile(
          title: Text(
            l10n.accounts,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        if (_failed)
          ListTile(
            title: Semantics(
              liveRegion: true,
              child: Text(l10n.accountChangeFailed),
            ),
            textColor: Theme.of(context).colorScheme.error,
          ),
        for (final status in state?.accounts ?? const <AccountStatus>[])
          _AccountTile(
            status: status,
            selected: status.account.id == state?.selectedId,
            enabled: !_busy,
            onSelect: () => _select(status.account.id),
            onLogOut: () => _change(() => _accounts.logOut(status.account.id)),
            onLogOutKeepFiles: canKeepFiles
                ? () => _change(
                    () => _accounts.logOut(status.account.id, keepFiles: true),
                  )
                : null,
            onRemove: () => _remove(status),
          ),
        if (addPath != null)
          ListTile(
            leading: const Icon(Icons.add),
            title: Text(l10n.addAccount),
            enabled: !_busy,
            onTap: () {
              final router = GoRouter.of(context);
              Navigator.pop(context);
              router.go(addPath);
            },
          ),
      ],
    );
  }

  Future<void> _select(String id) async {
    if (ref.read(accountsNotifierProvider).value?.selectedId != id) {
      if (!await _change(() => _accounts.select(id))) return;
    }
    if (!mounted) return;
    // The router may have closed this already.
    if (ModalRoute.of(context)?.isActive ?? false) Navigator.pop(context);
  }

  Future<void> _remove(AccountStatus status) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RemoveAccountDialog(username: status.account.username),
    );
    if (confirmed != true || !mounted) return;
    await _change(() => _accounts.remove(status.account.id));
  }

  /// Returns whether [action] worked.
  Future<bool> _change(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    var worked = false;
    try {
      await action();
      worked = true;
    } on Exception {
      // Its text may be private. The user only needs to know that it failed.
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _failed = !worked;
      });
    }
    return worked;
  }
}

enum _Action { logOut, logOutKeepFiles, remove }

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.status,
    required this.selected,
    required this.enabled,
    required this.onSelect,
    required this.onLogOut,
    required this.onLogOutKeepFiles,
    required this.onRemove,
  });

  final AccountStatus status;
  final bool selected;
  final bool enabled;
  final VoidCallback onSelect;
  final VoidCallback onLogOut;

  /// Null where files cannot be kept.
  final VoidCallback? onLogOutKeepFiles;

  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final account = status.account;

    return ListTile(
      selected: selected,
      enabled: enabled,
      leading: Icon(
        selected ? Icons.check_circle : Icons.account_circle_outlined,
      ),
      title: Text(account.username),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(account.serverUrl.toString()),
          if (!status.loggedIn) Text(l10n.accountLoggedOut),
        ],
      ),
      onTap: onSelect,
      trailing: PopupMenuButton<_Action>(
        enabled: enabled,
        tooltip: l10n.accountActions(account.username),
        icon: const Icon(Icons.more_vert),
        onSelected: (action) => switch (action) {
          _Action.logOut => onLogOut(),
          _Action.logOutKeepFiles => onLogOutKeepFiles?.call(),
          _Action.remove => onRemove(),
        },
        itemBuilder: (_) => [
          if (status.loggedIn) ...[
            PopupMenuItem(
              value: _Action.logOut,
              child: ListTile(
                leading: const Icon(Icons.logout),
                title: Text(l10n.logOut),
                subtitle: Text(l10n.logOutHint),
              ),
            ),
            if (onLogOutKeepFiles != null)
              PopupMenuItem(
                value: _Action.logOutKeepFiles,
                child: ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: Text(l10n.logOutKeepFiles),
                  subtitle: Text(l10n.logOutKeepFilesHint),
                ),
              ),
          ],
          PopupMenuItem(
            value: _Action.remove,
            child: ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(l10n.removeAccount),
              subtitle: Text(l10n.removeAccountHint),
            ),
          ),
        ],
      ),
    );
  }
}
