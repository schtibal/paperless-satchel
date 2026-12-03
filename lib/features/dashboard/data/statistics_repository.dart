import 'dart:convert';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/dashboard/domain/statistics.dart';

const _setting = 'statistics';

/// The statistics of an account, kept in its settings as the server's JSON.
class StatisticsRepository {
  StatisticsRepository({required this._client, required this._database});

  final ApiClient _client;
  final AccountDatabase _database;

  /// What the device has. Null if nothing.
  Future<Statistics?> cached() async {
    final text = await _database.setting(_setting);
    if (text == null) return null;
    try {
      return Statistics.fromJson(jsonDecode(text));
    } on FormatException {
      return null;
    }
  }

  /// Retrieves and keeps them. Null, and nothing kept, if the user may not
  /// see them.
  Future<Statistics?> fetch({Future<void>? cancel}) async {
    final JsonObject json;
    try {
      json = await _client.get('statistics/', cancel: cancel);
    } on NoPermissionException {
      await _database.setSetting(_setting, null);
      return null;
    }
    final statistics = Statistics.fromJson(json);
    await _database.setSetting(
      _setting,
      statistics == null ? null : jsonEncode(json),
    );
    return statistics;
  }
}
