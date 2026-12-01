import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Where the user types what to search for.
class SearchBox extends StatelessWidget {
  const SearchBox({
    required this.controller,
    required this.focus,
    this.hint,
    this.enabled = true,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focus;

  /// What an empty box says, if not just that it is for searching.
  final String? hint;

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    // Not a part of the title of the bar.
    return Semantics(
      container: true,
      child: ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, value, _) => TextField(
          controller: controller,
          focusNode: focus,
          enabled: enabled,
          autocorrect: false,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: hint ?? l10n.search,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: value.text.isEmpty || !enabled
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    tooltip: l10n.clearSearch,
                    onPressed: () {
                      controller.clear();
                      focus.requestFocus();
                    },
                  ),
            filled: true,
            fillColor: colors.surfaceContainerHigh,
            isDense: true,
            border: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(28)),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
    );
  }
}
