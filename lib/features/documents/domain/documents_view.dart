import 'package:equatable/equatable.dart';

/// How the browser shows documents.
enum DocumentsView {
  list('list'),
  compact('compact'),
  thumbnails('thumbnails');

  const DocumentsView(this.saved);

  /// How it is stored.
  final String saved;

  /// What was stored, or null if that is nothing or of a newer app.
  static DocumentsView? parse(String? saved) {
    for (final view in values) {
      if (view.saved == saved) return view;
    }
    return null;
  }

  /// The view until the user has chosen one.
  static DocumentsView standard({required bool wide}) =>
      wide ? thumbnails : compact;
}

/// The views that the user has chosen, one for each orientation.
class ChosenViews extends Equatable {
  const ChosenViews({this.portrait, this.landscape});

  final DocumentsView? portrait;
  final DocumentsView? landscape;

  DocumentsView? of({required bool landscape}) =>
      landscape ? this.landscape : portrait;

  ChosenViews choose(DocumentsView view, {required bool landscape}) =>
      ChosenViews(
        portrait: landscape ? portrait : view,
        landscape: landscape ? view : this.landscape,
      );

  @override
  List<Object?> get props => [portrait, landscape];
}
