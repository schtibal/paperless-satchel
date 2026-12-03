import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/features/dashboard/domain/statistics.dart';
import 'package:paperless_satchel/features/dashboard/presentation/statistics_notifier.dart';

/// Statistics for tests.
const fakeStatistics = Statistics(
  documentsTotal: 1204,
  documentsInbox: 3,
  inboxTags: [5],
  characterCount: 98765,
  currentAsn: 42,
  fileTypes: [
    (mimeType: 'application/pdf', count: 903),
    (mimeType: 'image/png', count: 301),
  ],
);

/// Has the statistics that a test gives it, and asks no server.
class FakeStatisticsNotifier extends StatisticsNotifier {
  FakeStatisticsNotifier(super.accountId, this._initial);

  final StatisticsState _initial;

  int refreshes = 0;

  @override
  StatisticsState build() => _initial;

  @override
  Future<void> refresh() async => refreshes++;
}

/// The statistics of every account. [created] hears each notifier.
Override statisticsOverride({
  StatisticsState state = const StatisticsState(
    statistics: fakeStatistics,
    read: true,
    fetched: true,
  ),
  void Function(FakeStatisticsNotifier notifier)? created,
}) => statisticsNotifierProvider.overrideWith2((accountId) {
  final notifier = FakeStatisticsNotifier(accountId, state);
  created?.call(notifier);
  return notifier;
});
