import 'package:equatable/equatable.dart';

import 'package:paperless_satchel/features/documents/domain/documents_view.dart';

/// One condition of a saved view, as the server keeps it.
class FilterRule extends Equatable {
  const FilterRule(this.type, this.value);

  /// The number of the rule type.
  final int type;

  /// Its value as text. Null for some rules, such as "has no correspondent".
  final String? value;

  @override
  List<Object?> get props => [type, value];

  // Values can be search terms.
  @override
  bool get stringify => false;
}

/// A saved view of the user's documents, made in the web app.
class SavedView extends Equatable {
  const SavedView({
    required this.id,
    required this.name,
    this.icon,
    this.sortField,
    this.sortReverse = false,
    this.filterRules = const [],
    this.pageSize,
    this.displayMode,
    this.displayFields,
  });

  final int id;
  final String name;

  /// The name of its icon in the web app, if it has one.
  final String? icon;

  /// The field that the server sorts by, if any.
  final String? sortField;
  final bool sortReverse;
  final List<FilterRule> filterRules;

  /// How many documents the dashboard shows.
  final int? pageSize;

  /// As the web app names it: `table`, `smallCards` or `largeCards`.
  final String? displayMode;

  /// As the web app names them, in order. Null if not set.
  final List<String>? displayFields;

  /// How the browser shows its documents.
  DocumentsView get documentsView => switch (displayMode) {
    'table' => DocumentsView.list,
    'largeCards' => DocumentsView.thumbnails,
    // Small cards, also when not set, as in the web app.
    _ => DocumentsView.compact,
  };

  /// How the dashboard shows its documents: a table if not set, as in the
  /// web app.
  DocumentsView get dashboardView => switch (displayMode) {
    'smallCards' => DocumentsView.compact,
    'largeCards' => DocumentsView.thumbnails,
    _ => DocumentsView.list,
  };

  SavedView copyWith({
    int? id,
    String? name,
    String? icon,
    String? sortField,
    bool? sortReverse,
    List<FilterRule>? filterRules,
    int? pageSize,
    String? displayMode,
    List<String>? displayFields,
  }) => SavedView(
    id: id ?? this.id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    sortField: sortField ?? this.sortField,
    sortReverse: sortReverse ?? this.sortReverse,
    filterRules: filterRules ?? this.filterRules,
    pageSize: pageSize ?? this.pageSize,
    displayMode: displayMode ?? this.displayMode,
    displayFields: displayFields ?? this.displayFields,
  );

  @override
  List<Object?> get props => [
    id,
    name,
    icon,
    sortField,
    sortReverse,
    filterRules,
    pageSize,
    displayMode,
    displayFields,
  ];

  // Names and rules are personal.
  @override
  bool get stringify => false;
}
