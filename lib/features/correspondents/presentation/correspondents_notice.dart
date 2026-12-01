import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// A text below the list, with a button to try again.
class CorrespondentsNotice extends StatelessWidget {
  const CorrespondentsNotice({
    required this.text,
    required this.onRetry,
    super.key,
  });

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 4),
          child: SingleChildScrollView(
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Semantics(liveRegion: true, child: Text(text)),
                TextButton(
                  onPressed: onRetry,
                  child: Text(AppLocalizations.of(context).retry),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
