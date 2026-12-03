import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/view_settings.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/features/saved_views/presentation/views_expanded_provider.dart';

import 'fake_saved_views_server.dart';

/// Saved views for tests, in the order of the server.
final fakeSavedViews = [
  tagView(4, 'Bills', 5, icon: 'receipt'),
  tagView(9, 'Unpaid', 1, icon: 'inbox'),
  const SavedView(
    id: 2,
    name: 'Everything about the house, the garden and the garage',
    displayMode: 'table',
  ),
  tagView(7, 'Taxes', 6),
];

/// Unpaid, the long name and Bills in the sidebar, with counts.
final fakeViewsState = SavedViewsState(
  views: fakeSavedViews,
  settings: const ViewSettings(sidebarIds: [4, 9, 2], sidebarOrder: [9, 2]),
  counts: const {4: 12, 9: 1204, 2: 3},
  read: true,
  fetched: true,
  loading: false,
);

/// Has the views that a test gives it, and asks no server.
class FakeSavedViews extends SavedViewsNotifier {
  FakeSavedViews(super.accountId, this._initial);

  final SavedViewsState _initial;

  /// Whether each refresh that was asked for was quiet.
  final refreshes = <bool>[];

  /// Hears each refresh as it is asked for.
  void Function()? onRefresh;

  @override
  SavedViewsState build() => _initial;

  @override
  Future<void> refresh({bool quiet = false}) async {
    onRefresh?.call();
    refreshes.add(quiet);
  }

  /// Has these from now on, as after an answer of the server.
  void show(SavedViewsState views) => state = views;
}

/// Keeps it in memory.
class FakeViewsExpanded extends ViewsExpandedNotifier {
  FakeViewsExpanded([this._initial = true]);

  final bool _initial;

  @override
  Future<bool> build() async => _initial;

  @override
  Future<void> toggle() async => state = AsyncData(!(state.value ?? true));
}

/// The views of every account, from [views] or [fakeViewsState], and whether
/// they are expanded. [created] hears each notifier.
List<Override> savedViewsOverrides({
  SavedViewsState Function(String accountId)? views,
  bool expanded = true,
  void Function(FakeSavedViews notifier)? created,
}) => [
  savedViewsNotifierProvider.overrideWith2((accountId) {
    final notifier = FakeSavedViews(
      accountId,
      views?.call(accountId) ?? fakeViewsState,
    );
    created?.call(notifier);
    return notifier;
  }),
  viewsExpandedNotifierProvider.overrideWith(() => FakeViewsExpanded(expanded)),
];
