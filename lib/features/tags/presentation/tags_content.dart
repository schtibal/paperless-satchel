import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/list_notice.dart';
import 'package:paperless_satchel/shared/page_message.dart';
import 'package:paperless_satchel/shared/whole_list_notifier.dart';

/// Tags, and what there is to say about them.
class TagsContent extends StatelessWidget {
  const TagsContent({
    required this.state,
    required this.child,
    required this.onRetry,
    super.key,
  });

  final WholeListState<DocumentTag> state;

  /// The tags. Null if none matches.
  final Widget? child;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (state.items.isEmpty && !state.loading) {
      return switch (state.error) {
        null => PageMessage(text: l10n.noTags),
        final error => PageMessage(
          text: _isConnection(error)
              ? l10n.tagsErrorConnection
              : l10n.tagsErrorOther,
          onRetry: onRetry,
        ),
      };
    }
    final notice = _notice(l10n);

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: notice != null,
              child: _tags(l10n),
            ),
          ),
          // Below the tags, which do not move.
          if (notice != null)
            ConstrainedBox(
              // Leaves something of the tags, when text is large.
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * 0.4,
              ),
              child: ListNotice(text: notice, onRetry: onRetry),
            ),
        ],
      ),
    );
  }

  Widget _tags(AppLocalizations l10n) {
    final child = this.child;
    if (child == null) {
      return state.loading
          ? Center(
              child: CircularProgressIndicator(semanticsLabel: l10n.loading),
            )
          : PageMessage(text: l10n.noTagsMatch);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (state.loading)
          PositionedDirectional(
            top: 0,
            start: 0,
            end: 0,
            child: LinearProgressIndicator(semanticsLabel: l10n.loadingMore),
          ),
      ],
    );
  }

  String? _notice(AppLocalizations l10n) {
    if (state.loading) return null;
    if (state.error case final error? when _isConnection(error)) {
      return state.complete ? l10n.tagsOffline : l10n.tagsOfflineIncomplete;
    }
    if (!state.complete) return l10n.tagsIncomplete;
    return state.error == null ? null : l10n.tagsNotUpdated;
  }

  static bool _isConnection(Object error) =>
      error is NoConnectionException || error is RequestTimeoutException;
}
