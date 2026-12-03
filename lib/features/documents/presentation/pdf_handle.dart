import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// An entry of a PDF's outline.
class PdfOutlineEntry extends Equatable {
  const PdfOutlineEntry(this.title, {this.page, this.children = const []});

  final String title;

  /// Counted from 1. Null if it leads nowhere that the app can go.
  final int? page;
  final List<PdfOutlineEntry> children;

  @override
  List<Object?> get props => [title, page, children];
}

/// What a search in a PDF has found so far.
class PdfSearchState extends Equatable {
  const PdfSearchState({
    this.active = false,
    this.count = 0,
    this.current,
    this.searching = false,
    this.progress,
    this.limitReached = false,
    this.noText = false,
  });

  /// Whether there is a search.
  final bool active;

  /// How many matches were found so far.
  final int count;

  /// Which is shown, from 0.
  final int? current;

  final bool searching;

  /// From 0 to 1, while searching.
  final double? progress;

  /// Whether more were found than are kept.
  final bool limitReached;

  /// Whether the document has no text at all.
  final bool noText;

  @override
  List<Object?> get props => [
    active,
    count,
    current,
    searching,
    progress,
    limitReached,
    noText,
  ];
}

/// What the widget that shows a PDF can do. It attaches itself to a
/// [PdfHandle].
abstract interface class PdfActions {
  Future<List<PdfOutlineEntry>> outline();

  /// Shows page [page], counted from 1.
  void goToPage(int page);

  /// Searches for [text] in place of the last search, from page [fromPage].
  void search(String text, {required int fromPage});

  void nextMatch();
  void previousMatch();
  void endSearch();
}

/// Lets the page that shows a PDF move in it and search it, in types of the
/// app's own. What is asked before the PDF is shown does nothing.
class PdfHandle extends ChangeNotifier {
  PdfActions? _actions;
  PdfSearchState _search = const PdfSearchState();

  PdfSearchState get searchState => _search;

  void attach(PdfActions actions) => _actions = actions;

  void detach(PdfActions actions) {
    if (!identical(_actions, actions)) return;
    _actions = null;
    report(const PdfSearchState());
  }

  /// For the widget, which tells what its search found.
  void report(PdfSearchState state) {
    if (state == _search) return;
    _search = state;
    notifyListeners();
  }

  Future<List<PdfOutlineEntry>> outline() =>
      _actions?.outline() ?? Future.value(const []);

  void goToPage(int page) => _actions?.goToPage(page);

  void search(String text, {required int fromPage}) =>
      _actions?.search(text, fromPage: fromPage);

  void nextMatch() => _actions?.nextMatch();

  void previousMatch() => _actions?.previousMatch();

  void endSearch() => _actions?.endSearch();
}
