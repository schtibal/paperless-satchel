import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

class StorageErrorPage extends ConsumerWidget {
  const StorageErrorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(startNotifierProvider);
    final updateNeeded = state is StorageFailed && state.updateNeeded;

    return Scaffold(
      appBar: AppBar(actions: const [AccountMenuButton()]),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            updateNeeded ? l10n.updateNeededTitle : l10n.storageErrorTitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Text(updateNeeded ? l10n.updateNeededText : l10n.storageErrorText),
          if (!updateNeeded) ...[
            const SizedBox(height: 24),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton(
                onPressed: ref.read(startNotifierProvider.notifier).retry,
                child: Text(l10n.retry),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
