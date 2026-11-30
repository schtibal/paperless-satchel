import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Returns true if the user confirms.
class RemoveAccountDialog extends StatelessWidget {
  const RemoveAccountDialog({required this.username, super.key});

  final String username;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      scrollable: true,
      title: Text(l10n.removeAccountQuestion),
      content: Text(l10n.removeAccountText(username)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            l10n.removeAccount,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
  }
}
