import 'package:equatable/equatable.dart';

import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';

/// What the user chose in the web app about their saved views.
class ViewSettings extends Equatable {
  const ViewSettings({
    this.sidebarIds = const [],
    this.sidebarOrder = const [],
    this.showCounts = true,
    this.dashboardIds = const [],
    this.dashboardOrder = const [],
  });

  /// Reads `settings.saved_views` of `/api/ui_settings/`. What is missing or
  /// not understood has its default.
  factory ViewSettings.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const ViewSettings();
    return ViewSettings(
      sidebarIds: _ids(json['sidebar_views_visible_ids']),
      sidebarOrder: _ids(json['sidebar_views_sort_order']),
      showCounts: switch (json['sidebar_views_show_count']) {
        final bool show => show,
        _ => true,
      },
      dashboardIds: _ids(json['dashboard_views_visible_ids']),
      dashboardOrder: _ids(json['dashboard_views_sort_order']),
    );
  }

  /// The IDs in [json], if it is a list.
  static List<int> _ids(Object? json) => [
    if (json is List<Object?>)
      for (final id in json)
        if (id is int) id,
  ];

  /// The views in the sidebar.
  final List<int> sidebarIds;
  final List<int> sidebarOrder;

  /// Whether the sidebar shows how many documents each view has.
  final bool showCounts;

  /// The views on the dashboard.
  final List<int> dashboardIds;
  final List<int> dashboardOrder;

  /// The views in the sidebar, in the user's order.
  List<SavedView> sidebar(List<SavedView> views) =>
      arrangeViews(views, visible: sidebarIds, order: sidebarOrder);

  /// The views on the dashboard, in the user's order.
  List<SavedView> dashboard(List<SavedView> views) =>
      arrangeViews(views, visible: dashboardIds, order: dashboardOrder);

  ViewSettings copyWith({
    List<int>? sidebarIds,
    List<int>? sidebarOrder,
    bool? showCounts,
    List<int>? dashboardIds,
    List<int>? dashboardOrder,
  }) => ViewSettings(
    sidebarIds: sidebarIds ?? this.sidebarIds,
    sidebarOrder: sidebarOrder ?? this.sidebarOrder,
    showCounts: showCounts ?? this.showCounts,
    dashboardIds: dashboardIds ?? this.dashboardIds,
    dashboardOrder: dashboardOrder ?? this.dashboardOrder,
  );

  @override
  List<Object?> get props => [
    sidebarIds,
    sidebarOrder,
    showCounts,
    dashboardIds,
    dashboardOrder,
  ];
}

/// Those of [views] whose ID is in [visible]: first in [order], then the others
/// in the order of [views]. IDs that are not in [views] are skipped.
List<SavedView> arrangeViews(
  List<SavedView> views, {
  required List<int> visible,
  required List<int> order,
}) {
  final shown = {
    for (final view in views)
      if (visible.contains(view.id)) view.id: view,
  };
  return [for (final id in order.toSet()) ?shown.remove(id), ...shown.values];
}
