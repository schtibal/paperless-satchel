import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:paperless_satchel/features/documents/domain/link_address.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Opens an address in the device's browser or the app for its scheme.
/// Returns whether one could.
typedef LinkLauncher = Future<bool> Function(Uri address);

/// What opens links. Tests have another one.
final linkLauncherProvider = Provider<LinkLauncher>(
  (ref) => (address) async {
    try {
      // Never a view inside the app, which could be taken for it.
      return await launchUrl(address, mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  },
);

enum _Choice { open, copy }

/// Asks whether to open [address], and shows where it leads first. Refuses
/// schemes other than web, mail and phone.
Future<void> openLink(BuildContext context, WidgetRef ref, Uri address) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  final shown = LinkAddress.of(address);
  if (shown.kind == LinkKind.refused) return say(l10n.linkRefused);
  final launch = ref.read(linkLauncherProvider);

  final choice = await showDialog<_Choice>(
    context: context,
    // The router closes what is there when the account changes.
    useRootNavigator: true,
    builder: (context) => _LinkDialog(shown),
  );
  switch (choice) {
    case _Choice.open:
      if (!await launch(address)) say(l10n.linkNoApp);
    case _Choice.copy:
      // What is copied is what would be opened.
      await Clipboard.setData(ClipboardData(text: address.toString()));
      say(l10n.linkCopied);
    case null:
  }
}

class _LinkDialog extends StatelessWidget {
  const _LinkDialog(this.address);

  final LinkAddress address;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final warning = theme.colorScheme.error;

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 2),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    Widget caution(String text) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber, color: warning, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(color: warning),
            ),
          ),
        ],
      ),
    );

    final (title, siteLabel) = switch (address.kind) {
      LinkKind.mail => (l10n.linkMailTitle, l10n.linkMailTo),
      LinkKind.phone => (l10n.linkPhoneTitle, null),
      _ => (l10n.linkTitle, l10n.linkSite),
    };

    return AlertDialog(
      title: Text(title),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (siteLabel != null) label(siteLabel),
          // Without a limit of lines, so that a long one can be read.
          Text(address.site, style: theme.textTheme.titleLarge),
          if (address.userInfo case final name?)
            caution(l10n.linkUserInfo(name)),
          if (address.rest.isNotEmpty) ...[
            label(l10n.linkPath),
            Text(address.rest, style: theme.textTheme.bodyMedium),
          ],
          if (address.subject case final subject?) ...[
            label(l10n.linkMailSubject),
            Text(subject),
          ],
          if (address.body case final body?) ...[
            label(l10n.linkMailBody),
            Text(body),
          ],
          if (address.kind == LinkKind.web && !address.encrypted)
            caution(l10n.linkNotEncrypted),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_Choice.copy),
          child: Text(l10n.linkCopy),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_Choice.open),
          child: Text(l10n.linkOpen),
        ),
      ],
    );
  }
}
