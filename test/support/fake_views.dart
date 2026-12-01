import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_provider.dart';

/// Has the views that a test gives it, and keeps what is chosen in memory.
class FakeViews extends DocumentsViewNotifier {
  FakeViews([this._initial = const ChosenViews()]);

  /// The same view in both orientations.
  FakeViews.both(DocumentsView view)
    : _initial = ChosenViews(portrait: view, landscape: view);

  final FutureOr<ChosenViews> _initial;

  /// What loading throws, if anything.
  Error? loadError;

  /// What saving throws, if anything.
  Exception? error;

  @override
  Future<ChosenViews> build() async {
    if (loadError case final error?) throw error;
    return _initial;
  }

  @override
  Future<void> choose(DocumentsView view, {required bool landscape}) async {
    state = AsyncData(state.value!.choose(view, landscape: landscape));
    if (error case final error?) throw error;
  }
}

Override viewsOverride([FakeViews? views]) =>
    documentsViewNotifierProvider.overrideWith(() => views ?? FakeViews());
