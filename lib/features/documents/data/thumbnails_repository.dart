import 'dart:async';
import 'dart:io';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/request_slots.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';

/// The thumbnails of the documents of an account.
class ThumbnailsRepository {
  ThumbnailsRepository({required this._client, required this._cache});

  static const _kind = CachedKind.thumbnail;

  final ApiClient _client;
  final FileCache _cache;
  final _downloads = RequestSlots(4);

  /// The thumbnail in the cache, if there is one. Then, if the document was
  /// [modified] since, the one from the server.
  ///
  /// When that cannot be had, it is an error only if there is none in the cache.
  /// After [cancel] there is no error, because nobody would handle it.
  Stream<File> thumbnail(
    int documentId, {
    required DateTime modified,
    Future<void>? cancel,
  }) async* {
    var cancelled = false;
    unawaited(cancel?.then((_) => cancelled = true));
    CachedFile? cached;
    try {
      cached = await _cache.find(_kind, documentId);
      if (cached != null) {
        yield cached.file;
        if (cached.modified == modified) return;
      }
      final bytes = await _downloads.run(
        () => _client.getFile(
          'documents/$documentId/thumb/',
          type: 'image/',
          cancel: cancel,
        ),
        cancel: cancel,
      );
      yield await _cache.save(
        _kind,
        documentId,
        modified: modified,
        bytes: bytes,
      );
    } on Object catch (error) {
      if (cancelled || (cached != null && error is ApiException)) return;
      rethrow;
    }
  }
}
