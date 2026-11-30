import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';

/// The file in the [cache], if there is one. Then, if the document was
/// [modified] since, the one from [download].
///
/// When that cannot be had, it is an error only if there is none in the cache.
/// After [cancel] there is no error, because nobody would handle it.
Stream<File> cachedThenNew({
  required FileCache cache,
  required CachedKind kind,
  required int documentId,
  required DateTime modified,
  required Future<Uint8List> Function() download,
  Future<void>? cancel,
}) async* {
  var cancelled = false;
  unawaited(cancel?.then((_) => cancelled = true));
  CachedFile? cached;
  try {
    cached = await cache.find(kind, documentId);
    if (cached != null) {
      yield cached.file;
      if (cached.modified == modified) return;
    }
    final bytes = await download();
    yield await cache.save(kind, documentId, modified: modified, bytes: bytes);
  } on Object catch (error) {
    if (cancelled || (cached != null && error is ApiException)) return;
    rethrow;
  }
}
