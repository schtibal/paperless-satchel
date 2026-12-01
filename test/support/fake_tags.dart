import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/domain/tags_mode.dart';
import 'package:paperless_satchel/features/tags/presentation/all_tags_notifier.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_mode_provider.dart';
import 'package:paperless_satchel/shared/whole_list_notifier.dart';

import 'fake_search.dart';

/// Tags for tests, not in order.
const fakeTagList = [
  DocumentTag(id: 5, name: 'Tax', color: 0xFFE31A1C, documentCount: 1200),
  DocumentTag(id: 6, name: 'Health', color: 0xFFFFFF99, documentCount: 1),
  DocumentTag(
    id: 7,
    name: 'Überweisung with a name that is too long for one line of a phone',
    documentCount: 30,
  ),
  DocumentTag(id: 8, name: 'empty', color: 0xFF1F78B4, documentCount: 0),
  DocumentTag(id: 9, name: 'old'),
];

/// What pages show of [fakeTagList] that is not translated.
final fakeTagText = {for (final tag in fakeTagList) tag.name};

WholeListState<DocumentTag> tagsState({
  List<DocumentTag> items = fakeTagList,
  bool loading = false,
  bool complete = true,
  Object? error,
}) => WholeListState(
  items: items,
  loading: loading,
  complete: complete,
  error: error,
);

/// Has the mode that a test gives it, and keeps what is chosen in memory.
class FakeTagsMode extends TagsModeNotifier {
  FakeTagsMode([this._initial = TagsMode.list]);

  final FutureOr<TagsMode> _initial;

  /// What saving throws, if anything.
  Exception? error;

  @override
  Future<TagsMode> build() async => _initial;

  @override
  Future<void> choose(TagsMode mode) async {
    state = AsyncData(mode);
    if (error case final error?) throw error;
  }
}

Override tagsModeOverride([FakeTagsMode? mode]) =>
    tagsModeNotifierProvider.overrideWith(() => mode ?? FakeTagsMode());

/// What the page of tags needs.
List<Override> tagsOverrides({FakeAllTags? tags, FakeTagsMode? mode}) => [
  allTagsNotifierProvider.overrideWith2(
    (_) => tags ?? FakeAllTags(tagsState()),
  ),
  tagsModeOverride(mode),
];
