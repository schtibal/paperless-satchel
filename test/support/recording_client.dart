import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/metadata/answer_recorder.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';

/// A client that saves what it receives in [database], as that of an account
/// does. Related records are not requested.
ApiClient recordingClient(
  http.Client httpClient,
  AccountDatabase database, {
  String server = 'https://docs.example.com',
}) => ApiClient(
  serverUrl: Uri.parse(server),
  httpClient: httpClient,
  token: 'token',
  onAnswer: AnswerRecorder(Future.value(database)).record,
);
