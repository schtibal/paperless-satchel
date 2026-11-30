import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _backup = MethodChannel('io.github.schtibal.satchel/backup');

/// Where the app keeps its files.
class AppDirectories {
  const AppDirectories({required this.databases, required this.cache});

  /// Not the cache folder, which the system may empty.
  static Future<AppDirectories> ofDevice() async {
    final support = await getApplicationSupportDirectory();
    final databases = Directory(p.join(support.path, 'databases'));
    await keepOutOfBackups(databases);
    final cache = await getApplicationCacheDirectory();
    return AppDirectories(
      databases: databases,
      // The system and Flutter keep files there too.
      cache: Directory(p.join(cache.path, 'files')),
    );
  }

  /// Kept out of device backups. May not exist yet.
  final Directory databases;

  /// What can be downloaded again. The system may empty it. May not exist yet.
  final Directory cache;
}

/// Creates [folder] and, on iOS, excludes it from backups. On Android, the
/// whole app is excluded in the manifest.
///
/// Fails rather than let a database be backed up.
Future<void> keepOutOfBackups(Directory folder) async {
  await folder.create(recursive: true);
  if (defaultTargetPlatform != TargetPlatform.iOS) return;
  await _backup.invokeMethod<void>('exclude', folder.path);
}
