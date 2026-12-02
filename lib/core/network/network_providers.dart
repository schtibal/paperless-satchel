import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/metadata/answer_recorder.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';

final httpClientProvider = Provider<http.Client>((ref) {
  final client = createHttpClient();
  ref.onDispose(client.close);
  return client;
});

/// The client of the account with an ID. An error while it is logged out, which
/// cancels its requests.
final apiClientProvider = FutureProvider.family<ApiClient, String>((
  ref,
  id,
) async {
  final httpClient = ref.watch(httpClientProvider);
  final refused = ref.read(refusedTokensNotifierProvider.notifier);
  ref.watch(accountsNotifierProvider.select((state) => state.value?.byId(id)));
  final state = await ref.read(accountsNotifierProvider.future);
  final status = state.byId(id);
  if (status == null || !status.loggedIn) throw const NotLoggedInException();
  final store = await ref.read(accountStoreProvider.future);
  final secrets = await store.secrets(id);
  // Logged out, or in again, while this was waiting.
  if (!ref.mounted) throw const NotLoggedInException();

  // Not watched: the client stays when the database fails to open.
  final database = ref.read(accountDatabaseProvider(id).future)..ignore();
  late final ApiClient client;
  final recorder = AnswerRecorder(
    database,
    request: (path, ids) => client.get(
      path,
      query: {'id__in': ids.join(','), 'page_size': '${ids.length}'},
    ),
  );
  client = ApiClient(
    serverUrl: status.account.serverUrl,
    httpClient: httpClient,
    token: secrets.token,
    onTokenRefused: () => refused.report(id, status.loginNumber),
    onAnswer: recorder.record,
  );
  ref.onDispose(client.close);
  return client;
}, retry: noRetry);

/// The logins whose token was refused, by account ID.
final refusedTokensNotifierProvider =
    NotifierProvider<RefusedTokensNotifier, Map<String, int>>(
      RefusedTokensNotifier.new,
    );

class RefusedTokensNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {};

  void report(String id, int loginNumber) =>
      state = {...state, id: loginNumber};
}

/// Whether the server refused the token of the account with an ID, so that its
/// user has to log in again.
final tokenRefusedProvider = Provider.family<bool, String>((ref, id) {
  final status = ref.watch(
    accountsNotifierProvider.select((state) => state.value?.byId(id)),
  );
  final refused = ref.watch(
    refusedTokensNotifierProvider.select((logins) => logins[id]),
  );
  return status != null && status.loggedIn && refused == status.loginNumber;
});
