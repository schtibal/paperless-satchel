import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/presentation/all_correspondents_notifier.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/presentation/all_tags_notifier.dart';
import 'package:paperless_satchel/shared/whole_list_notifier.dart';

import 'fake_correspondents.dart';
import 'fake_documents.dart';

/// Has the tags that a test gives it, and counts retries.
class FakeAllTags extends AllTagsNotifier {
  FakeAllTags([WholeListState<DocumentTag>? initial])
    : _initial =
          initial ??
          WholeListState(
            items: fakeTags.values.toList(),
            loading: false,
            complete: true,
          ),
      super('a');

  final WholeListState<DocumentTag> _initial;
  int retries = 0;

  /// Whether somebody looks.
  bool used = false;

  @override
  WholeListState<DocumentTag> build() {
    used = true;
    ref.onDispose(() => used = false);
    return _initial;
  }

  void become(WholeListState<DocumentTag> value) => state = value;

  @override
  void retry() => retries++;
}

/// Has the correspondents that a test gives it, and counts retries.
class FakeAllCorrespondents extends AllCorrespondentsNotifier {
  FakeAllCorrespondents([WholeListState<Correspondent>? initial])
    : _initial =
          initial ??
          WholeListState(
            items: fakeCorrespondentList,
            loading: false,
            complete: true,
          ),
      super('a');

  final WholeListState<Correspondent> _initial;
  int retries = 0;

  @override
  WholeListState<Correspondent> build() => _initial;

  void become(WholeListState<Correspondent> value) => state = value;

  @override
  void retry() => retries++;
}

/// The tags and correspondents that can be found.
List<Override> searchOverrides({
  FakeAllTags? tags,
  FakeAllCorrespondents? correspondents,
}) => [
  allTagsNotifierProvider.overrideWith2((_) => tags ?? FakeAllTags()),
  allCorrespondentsNotifierProvider.overrideWith2(
    (_) => correspondents ?? FakeAllCorrespondents(),
  ),
];
