import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/app.dart';
import 'package:paperless_satchel/core/retry.dart';

void main() {
  runApp(const ProviderScope(retry: noRetry, child: SatchelApp()));
}
