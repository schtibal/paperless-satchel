import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

const _connectionTimeout = Duration(seconds: 15);

/// The client that reaches servers. It always verifies certificates, against
/// [trust] or, without it, against those that the device trusts.
http.Client createHttpClient({SecurityContext? trust}) => IOClient(
  HttpClient(context: trust)
    ..connectionTimeout = _connectionTimeout
    // A token must not go through a proxy named in the environment.
    ..findProxy = (_) => 'DIRECT',
);
