import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondent_row.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_notifier.dart';
import 'package:paperless_satchel/features/correspondents/presentation/filter_dialog.dart';
import 'package:paperless_satchel/features/correspondents/presentation/sort_button.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/list_notice.dart';
import 'package:paperless_satchel/shared/page_message.dart';
import 'package:paperless_satchel/shared/steady_list.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The list of correspondents.
class CorrespondentsPage extends ConsumerStatefulWidget {
  const CorrespondentsPage({
    required this.accountId,
    required this.onOpen,
    super.key,
  });

  final String accountId;

  /// Shows the documents of the correspondent with an ID.
  final void Function(int id) onOpen;

  @override
  ConsumerState<CorrespondentsPage> createState() => _CorrespondentsPageState();
}

class _CorrespondentsPageState extends ConsumerState<CorrespondentsPage> {
  final _scrolling = ScrollController(keepScrollOffset: false);
  bool _started = false;

  @override
  void dispose() {
    _scrolling.dispose();
    super.dispose();
  }

  CorrespondentsNotifier get _notifier =>
      ref.read(correspondentsNotifierProvider(widget.accountId).notifier);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(correspondentsNotifierProvider(widget.accountId));
    final filter = state.filter;

    // Around the scaffold, which scrolls it when the status bar of iOS is tapped.
    return PrimaryScrollController(
      controller: _scrolling,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: isMenuPanelHidden(context, ref)
              ? const ShowMenuButton()
              : null,
          title: Text(l10n.menuCorrespondents),
          actions: [
            IconButton(
              icon: Badge(
                isLabelVisible: filter.isActive,
                child: Icon(
                  filter.isActive
                      ? Icons.filter_alt
                      : Icons.filter_alt_outlined,
                ),
              ),
              isSelected: filter.isActive,
              tooltip: filter.isActive ? l10n.filterActive : l10n.filter,
              onPressed: () async {
                final chosen = await showFilterDialog(context, filter);
                if (chosen != null && mounted) _notifier.filterBy(chosen);
              },
            ),
            SortButton(sort: state.sort, onSelected: _notifier.sortBy),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final rowHeight = CorrespondentRow.height(context);
            _start(constraints.maxHeight, rowHeight);
            return _Content(
              state: state,
              height: constraints.maxHeight,
              rowHeight: rowHeight,
              controller: _scrolling,
              onOpen: widget.onOpen,
              onRetry: _notifier.retry,
            );
          },
        ),
      ),
    );
  }

  /// The first request gets two screens.
  void _start(double height, double rowHeight) {
    if (_started) return;
    _started = true;
    final rows = (2 * height / rowHeight).ceil().clamp(10, 250);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _notifier.start(firstCount: rows);
    });
  }
}

class _Content extends StatelessWidget {
  const _Content({
    required this.state,
    required this.height,
    required this.rowHeight,
    required this.controller,
    required this.onOpen,
    required this.onRetry,
  });

  final CorrespondentsState state;

  /// Of all of it.
  final double height;

  final double rowHeight;
  final ScrollController controller;
  final void Function(int id) onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (state.isEmpty && !state.loading) {
      return switch (state.error) {
        null => PageMessage(text: l10n.noCorrespondents),
        final error => PageMessage(
          text: _isConnection(error)
              ? l10n.correspondentsErrorConnection
              : l10n.correspondentsErrorOther,
          onRetry: onRetry,
        ),
      };
    }
    final notice = _notice(l10n);

    return Column(
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: notice != null,
            child: _list(context, l10n),
          ),
        ),
        // Below the list, which does not move.
        if (notice != null)
          ConstrainedBox(
            // Leaves something of the list, when text is large.
            constraints: BoxConstraints(maxHeight: height * 0.4),
            child: ListNotice(text: notice, onRetry: onRetry),
          ),
      ],
    );
  }

  Widget _list(BuildContext context, AppLocalizations l10n) {
    if (state.shown.isEmpty) {
      return state.loading
          ? Center(
              child: CircularProgressIndicator(semanticsLabel: l10n.loading),
            )
          : PageMessage(text: l10n.noCorrespondentsMatch);
    }
    return Stack(
      children: [
        SteadyList(
          items: state.shown,
          idOf: (correspondent) => correspondent.id,
          arrangement: state.arrangement,
          rowHeight: rowHeight,
          controller: controller,
          rowOf: (correspondent) => CorrespondentRow(
            correspondent: correspondent,
            onOpen: () => onOpen(correspondent.id),
          ),
        ),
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
      return state.complete
          ? l10n.correspondentsOffline
          : l10n.correspondentsOfflineIncomplete;
    }
    if (!state.complete) return l10n.correspondentsIncomplete;
    return state.error == null ? null : l10n.correspondentsNotUpdated;
  }

  static bool _isConnection(Object error) =>
      error is NoConnectionException || error is RequestTimeoutException;
}
