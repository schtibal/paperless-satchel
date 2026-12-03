import 'dart:async';

import 'package:flutter/semantics.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/dashboard/presentation/statistics_notifier.dart';
import 'package:paperless_satchel/features/dashboard/presentation/statistics_section.dart';
import 'package:paperless_satchel/features/dashboard/presentation/view_section.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/field_names_provider.dart';
import 'package:paperless_satchel/features/home/presentation/menu_choice.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/list_notice.dart';
import 'package:paperless_satchel/shared/on_resume.dart';
import 'package:paperless_satchel/shared/reconnect.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// How wide the content is at most, in a wide window.
const _maxWidth = 960.0;

/// The first page: a greeting, the saved views that the user chose for it, and
/// statistics.
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({required this.accountId, super.key});

  final String accountId;

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  String get _accountId => widget.accountId;

  /// Asks the server for everything on the page again. A [quiet] refresh of
  /// the views and their documents is skipped soon after they arrived.
  Future<void> _refresh({required bool quiet}) {
    final views = ref.read(savedViewsNotifierProvider(_accountId));
    return Future.wait([
      ref
          .read(savedViewsNotifierProvider(_accountId).notifier)
          .refresh(quiet: quiet),
      ref.read(statisticsNotifierProvider(_accountId).notifier).refresh(),
      ref.read(fieldNamesNotifierProvider(_accountId).notifier).refresh(),
      for (final view in views.settings.dashboard(views.views))
        ref
            .read(
              documentsNotifierProvider(
                DocumentsQuery(_accountId, viewId: view.id),
              ).notifier,
            )
            .refresh(quiet: quiet),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen(menuChoiceProvider, (_, choice) {
      if (choice?.entry == MenuEntry.dashboard) {
        unawaited(_refresh(quiet: true));
      }
    });

    return OnResume(
      onResume: () => unawaited(_refresh(quiet: true)),
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: isMenuPanelHidden(context, ref)
              ? const ShowMenuButton()
              : null,
          title: Text(l10n.menuDashboard),
        ),
        body: RefreshIndicator(
          onRefresh: () => _refresh(quiet: false),
          semanticsLabel: l10n.dashboardRefreshing,
          child: Semantics(
            customSemanticsActions: {
              CustomSemanticsAction(label: l10n.dashboardRefresh): () =>
                  unawaited(_refresh(quiet: false)),
            },
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: ListView(
                  // A short page can be pulled too.
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: _content(context, l10n),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final views = ref.watch(savedViewsNotifierProvider(_accountId));
    final statistics = ref.watch(
      statisticsNotifierProvider(_accountId)
          .select((state) => state.statistics),
    );
    final name = views.user.displayName;
    final dashboard = views.settings.dashboard(views.views);
    final notice = switch (views.error) {
      final error? when !views.fetched =>
        isConnectionError(error)
            ? l10n.dashboardOffline
            : l10n.dashboardNotUpdated,
      _ => null,
    };

    Widget note(String text) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      child: Text(
        text,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    return [
      Semantics(
        header: true,
        child: Text(
          name == null ? l10n.dashboardWelcome : l10n.dashboardGreeting(name),
          style: theme.textTheme.headlineSmall,
        ),
      ),
      const SizedBox(height: 16),
      if (notice != null) ...[
        ListNotice(
          text: notice,
          onRetry: () => unawaited(_refresh(quiet: false)),
        ),
        const SizedBox(height: 16),
      ],
      if (!views.read ||
          (views.views.isEmpty && views.loading && !views.fetched))
        Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: CircularProgressIndicator(semanticsLabel: l10n.loading),
          ),
        )
      else if (views.views.isEmpty)
        note(l10n.dashboardNoViews)
      else if (dashboard.isEmpty)
        note(l10n.dashboardNoneChosen)
      else
        for (final view in dashboard) ...[
          ViewSection(
            key: ValueKey(view.id),
            accountId: _accountId,
            view: view,
            user: views.user,
            count: views.counts[view.id],
          ),
          const SizedBox(height: 16),
        ],
      if (statistics != null)
        StatisticsSection(accountId: _accountId, statistics: statistics),
    ];
  }
}
