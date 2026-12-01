import 'dart:async';
import 'dart:typed_data';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/request_slots.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/features/documents/data/cached_files.dart';

/// The thumbnails of the documents of an account.
class ThumbnailsRepository {
  ThumbnailsRepository({required this._client, required this._cache});

  final ApiClient _client;
  final FileCache _cache;
  final _downloads = RequestSlots(4);

  /// The thumbnail in the cache, if there is one. Then, if the document was
  /// [modified] since, the one from the server. See [cachedThenNew].
  Stream<Uint8List> thumbnail(
    int documentId, {
    required DateTime modified,
    Future<void>? cancel,
  }) => cachedThenNew(
    cache: _cache,
    kind: CachedKind.thumbnail,
    documentId: documentId,
    modified: modified,
    cancel: cancel,
    download: () => _downloads.run(
      () => _client.getFile(
        'documents/$documentId/thumb/',
        type: 'image/',
        cancel: cancel,
      ),
      cancel: cancel,
    ),
  ).map((file) => file.bytes);
}
