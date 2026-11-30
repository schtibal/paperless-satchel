import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:paperless_satchel/core/storage/app_directories.dart';

/// Directories in a temporary folder, which is deleted after the test. On
/// Windows, that fails when a database in it is still open.
AppDirectories fakeAppDirectories() {
  final root = Directory.systemTemp.createTempSync('satchel_test_');
  addTearDown(() => root.deleteSync(recursive: true));
  return AppDirectories(
    databases: Directory(p.join(root.path, 'databases')),
    cache: Directory(p.join(root.path, 'cache')),
  );
}
