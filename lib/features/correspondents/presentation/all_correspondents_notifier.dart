import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_notifier.dart';
import 'package:paperless_satchel/shared/whole_list_notifier.dart';

/// All correspondents of the account with an ID, while somebody looks at them.
/// Without the filter and the order of their page.
final allCorrespondentsNotifierProvider = NotifierProvider.autoDispose
    .family<AllCorrespondentsNotifier, WholeListState<Correspondent>, String>(
      AllCorrespondentsNotifier.new,
    );

class AllCorrespondentsNotifier extends WholeListNotifier<Correspondent> {
  AllCorrespondentsNotifier(this.accountId);

  final String accountId;

  @override
  Future<WholeListSource<Correspondent>> watchSource() async {
    final repository = await ref.watch(
      correspondentsRepositoryProvider(accountId).future,
    );
    return (
      cached: repository.cached,
      fetch: (Future<void> cancel) => repository.fetch(
        firstCount: 250,
        sort: const CorrespondentSort(),
        cancel: cancel,
      ),
    );
  }

  @override
  int idOf(Correspondent item) => item.id;
}
