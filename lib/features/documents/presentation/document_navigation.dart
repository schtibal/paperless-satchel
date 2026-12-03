import 'package:flutter/foundation.dart';

import 'package:paperless_satchel/features/documents/presentation/pdf_handle.dart';

/// Where the reader is in a document, and the places to go back to after
/// jumps.
class DocumentNavigation extends ChangeNotifier {
  DocumentNavigation(this.handle);

  final PdfHandle handle;

  int _page = 1;
  int _count = 0;
  final _returns = <int>[];

  /// Counted from 1.
  int get page => _page;

  /// How many pages there are. 0 until the document is shown.
  int get count => _count;

  /// The page that "Back" returns to, if any.
  int? get returnPage => _returns.lastOrNull;

  /// The widget shows [page] of [count].
  void shown(int page, int count) {
    if (page == _page && count == _count) return;
    _page = page;
    _count = count;
    notifyListeners();
  }

  /// Goes to [page], and keeps the page shown to go back to. Returns whether
  /// the page exists.
  bool jumpTo(int page) {
    if (page < 1 || page > _count) return false;
    if (page != _page) {
      _returns.add(_page);
      notifyListeners();
    }
    handle.goToPage(page);
    return true;
  }

  /// Returns to the page before the last jump.
  void goBack() {
    if (_returns.isEmpty) return;
    handle.goToPage(_returns.removeLast());
    notifyListeners();
  }
}
