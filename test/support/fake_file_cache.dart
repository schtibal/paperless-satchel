import 'dart:io';

import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/encrypted_file.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';

/// A cache in [folder] with a key of its own.
FileCache fakeFileCache(AccountDatabase database, Directory folder) =>
    FileCache(database: database, folder: folder, key: newFileKey());
