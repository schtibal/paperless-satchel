import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/presentation/document_navigation.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Asks for a page of the document, and goes there.
Future<void> askForPage(
  BuildContext context,
  DocumentNavigation navigation,
) async {
  final page = await showDialog<int>(
    context: context,
    // The router closes what is there when the account changes.
    useRootNavigator: true,
    builder: (_) => _PageDialog(count: navigation.count),
  );
  if (page != null) navigation.jumpTo(page);
}

class _PageDialog extends StatefulWidget {
  const _PageDialog({required this.count});

  final int count;

  @override
  State<_PageDialog> createState() => _PageDialogState();
}

class _PageDialogState extends State<_PageDialog> {
  final _input = TextEditingController();
  bool _wrong = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _go() {
    final page = int.tryParse(_input.text.trim());
    if (page == null || page < 1 || page > widget.count) {
      setState(() => _wrong = true);
      return;
    }
    Navigator.of(context).pop(page);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final range = l10n.documentPageRange(widget.count);

    return AlertDialog(
      title: Text(l10n.documentGoToPage),
      content: TextField(
        controller: _input,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textInputAction: TextInputAction.go,
        onSubmitted: (_) => _go(),
        decoration: InputDecoration(
          labelText: l10n.documentPageField,
          helperText: _wrong ? null : range,
          errorText: _wrong ? range : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _go, child: Text(l10n.documentGo)),
      ],
    );
  }
}
