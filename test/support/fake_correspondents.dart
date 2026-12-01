import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/features/correspondents/domain/arrange.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_notifier.dart';

/// Correspondents for tests.
final fakeCorrespondentList = [
  Correspondent(
    id: 3,
    name: 'Northwind Energy',
    documentCount: 1200,
    lastDocument: DateTime(2026, 11, 24),
  ),
  Correspondent(
    id: 4,
    name: 'Café Müller & Söhne with a name that is too long for one line',
    documentCount: 1,
    lastDocument: DateTime(2026, 3, 8),
  ),
  const Correspondent(id: 5, name: 'Nobody', documentCount: 0),
];

/// What the page shows of [fakeCorrespondentList] that is not translated.
final fakeCorrespondentText = {
  for (final item in fakeCorrespondentList) item.name,
  'Nov 24, 2026',
  'Mar 8, 2026',
};

/// Has the correspondents that a test gives it, and remembers what is asked of it.
class FakeCorrespondents extends CorrespondentsNotifier {
  FakeCorrespondents({
    List<Correspondent>? all,
    this.loading = false,
    this.complete = true,
    this.error,
  }) : all = all ?? fakeCorrespondentList,
       super('a');

  List<Correspondent> all;
  final bool loading;
  final bool complete;
  final Object? error;

  final firstCounts = <int>[];
  int retries = 0;

  @override
  CorrespondentsState build() => _state(const CorrespondentsState());

  CorrespondentsState _state(CorrespondentsState state) => state.copyWith(
    shown: arrange(all, filter: state.filter, sort: state.sort),
    isEmpty: all.isEmpty,
    loading: loading,
    complete: complete,
    error: () => error,
  );

  /// More has arrived, or less is there.
  void become(List<Correspondent> all, {bool loading = false}) {
    this.all = all;
    state = _state(state).copyWith(loading: loading);
  }

  @override
  void start({required int firstCount}) => firstCounts.add(firstCount);

  @override
  void filterBy(CorrespondentFilter filter) => state = _state(
    state.copyWith(filter: filter, arrangement: state.arrangement + 1),
  );

  @override
  void sortBy(CorrespondentSort sort) => state = _state(
    state.copyWith(sort: sort, arrangement: state.arrangement + 1),
  );

  @override
  void retry() => retries++;
}

Override correspondentsOverride([FakeCorrespondents? fake]) =>
    correspondentsNotifierProvider.overrideWith2(
      (_) => fake ?? FakeCorrespondents(),
    );
