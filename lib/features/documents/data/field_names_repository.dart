import 'dart:convert';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/domain/field_names.dart';

const _setting = 'field_names';
const _pageSize = 100;

/// The lists of the server that the names come from, by path.
const _kinds = ['document_types', 'storage_paths', 'users', 'custom_fields'];

/// The names that the fields of documents need: document types, storage
/// paths, users and custom fields. Kept whole in the account's settings, as
/// the server's lists.
class FieldNamesRepository {
  FieldNamesRepository({required this._client, required this._database});

  final ApiClient _client;
  final AccountDatabase _database;

  /// What the device has. None if nothing, or if it cannot be read.
  Future<FieldNames> cached() async => FieldNames.fromJson(await _kept());

  Future<Map<String, Object?>> _kept() async {
    final text = await _database.setting(_setting);
    if (text == null) return {};
    try {
      return switch (jsonDecode(text)) {
        final Map<String, Object?> kept => kept,
        _ => {},
      };
    } on FormatException {
      return {};
    }
  }

  /// Retrieves all of each kind and keeps them. A kind that the user may not
  /// see has none. A kind that fails keeps what the device has; the error is
  /// thrown after the others are kept.
  Future<FieldNames> fetch({Future<void>? cancel}) async {
    final kept = await _kept();
    Object? failure;
    final lists = await Future.wait([
      for (final kind in _kinds)
        _all(kind, cancel).then<List<Object?>?>(
          (list) => list,
          onError: (Object error) {
            if (error is NoPermissionException) return const <Object?>[];
            failure ??= error;
            return null;
          },
        ),
    ]);
    for (final (index, kind) in _kinds.indexed) {
      if (lists[index] case final list?) kept[kind] = list;
    }
    await _database.setSetting(_setting, jsonEncode(kept));
    if (failure case final error?) return Future.error(error);
    return FieldNames.fromJson(kept);
  }

  Future<List<Object?>> _all(String kind, Future<void>? cancel) async {
    final all = <Object?>[];
    for (var number = 1; ; number++) {
      final page = ResultPage.fromJson(
        await _client.get(
          '$kind/',
          query: {'page': '$number', 'page_size': '$_pageSize'},
          cancel: cancel,
        ),
        (json) => json,
      );
      all.addAll(page.items);
      if (!page.hasNext) return all;
    }
  }
}
