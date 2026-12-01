import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Lets the user choose a filter. Null if they change nothing.
Future<CorrespondentFilter?> showFilterDialog(
  BuildContext context,
  CorrespondentFilter filter,
) => showDialog<CorrespondentFilter>(
  // On the root navigator. The router closes what is there when the account
  // changes.
  context: context,
  builder: (_) => _FilterDialog(filter),
);

class _FilterDialog extends StatefulWidget {
  const _FilterDialog(this.filter);

  final CorrespondentFilter filter;

  @override
  State<_FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<_FilterDialog> {
  late final _name = TextEditingController(text: widget.filter.name);
  late final _min = TextEditingController(text: _text(widget.filter.minCount));
  late final _max = TextEditingController(text: _text(widget.filter.maxCount));
  late DateTime? _from = widget.filter.from;
  late DateTime? _to = widget.filter.to;

  static String _text(int? number) => number == null ? '' : '$number';

  @override
  void dispose() {
    _name.dispose();
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _apply() => Navigator.pop(
    context,
    CorrespondentFilter(
      name: _name.text.trim(),
      minCount: int.tryParse(_min.text),
      maxCount: int.tryParse(_max.text),
      from: _from,
      to: _to,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    // All of it scrolls. Beside a keyboard, buttons that stay would leave no
    // room for the fields when text is large.
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 448),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Text(
                l10n.filter,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              TextField(
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(labelText: l10n.filterName),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _apply(),
              ),
              for (final (label, controller) in [
                (l10n.filterMinDocuments, _min),
                (l10n.filterMaxDocuments, _max),
              ])
                TextField(
                  controller: controller,
                  decoration: InputDecoration(labelText: label),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(9),
                  ],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _apply(),
                ),
              _DateField(
                label: l10n.filterLastFrom,
                date: _from,
                onChanged: (date) => setState(() => _from = date),
              ),
              _DateField(
                label: l10n.filterLastTo,
                date: _to,
                onChanged: (date) => setState(() => _to = date),
              ),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () =>
                        Navigator.pop(context, const CorrespondentFilter()),
                    child: Text(l10n.filterClear),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.cancel),
                  ),
                  FilledButton(
                    onPressed: _apply,
                    child: Text(l10n.filterApply),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onChanged,
  });

  final String label;
  final DateTime? date;
  final void Function(DateTime? date) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = this.date;

    return InputDecorator(
      isEmpty: date == null,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (date != null)
              IconButton(
                icon: const Icon(Icons.clear),
                tooltip: l10n.clearDate(label),
                onPressed: () => onChanged(null),
              ),
            IconButton(
              icon: const Icon(Icons.calendar_today_outlined),
              tooltip: l10n.chooseDate(label),
              onPressed: () => _choose(context),
            ),
          ],
        ),
      ),
      child: date == null
          ? null
          : Text(MaterialLocalizations.of(context).formatShortDate(date)),
    );
  }

  Future<void> _choose(BuildContext context) async {
    final now = DateTime.now();
    final chosen = await showDatePicker(
      context: context,
      initialDate: date ?? now,
      firstDate: DateTime(1800),
      lastDate: DateTime(now.year + 100),
    );
    if (chosen != null && context.mounted) onChanged(chosen);
  }
}
