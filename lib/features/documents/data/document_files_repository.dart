import 'dart:async';
import 'dart:typed_data';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/features/documents/data/cached_files.dart';

/// What there is of the file of a document.
sealed class DocumentFileState {
  const DocumentFileState();
}

/// There is none yet. The size is null as long as it is not known.
class DocumentDownloading extends DocumentFileState {
  const DocumentDownloading({this.received = 0, this.total});

  final int received;
  final int? total;
}

/// It is on the device.
class DocumentReady extends DocumentFileState {
  const DocumentReady({required this.name, required this.bytes});

  /// Another one for each version.
  final String name;

  final Uint8List bytes;
}

/// The PDFs of the documents of an account.
class DocumentFilesRepository {
  DocumentFilesRepository({required this._client, required this._cache});

  static const _kind = CachedKind.document;

  final ApiClient _client;
  final FileCache _cache;

  /// The file in the cache, if there is one. Then, if the document was [modified]
  /// since, the one from the server. As long as there is none, the progress.
  ///
  /// It is the archived version if there is one, otherwise the original. Errors
  /// and [cancel] are as in [cachedThenNew].
  Stream<DocumentFileState> document(
    int documentId, {
    required DateTime modified,
    Future<void>? cancel,
  }) {
    final states = StreamController<DocumentFileState>();
    var isShown = false;
    states.onListen = () {
      final files = cachedThenNew(
        cache: _cache,
        kind: _kind,
        documentId: documentId,
        modified: modified,
        cancel: cancel,
        download: () => _client.getFile(
          'documents/$documentId/preview/',
          type: 'application/pdf',
          cancel: cancel,
          onProgress: (received, total) {
            if (isShown) return;
            states.add(DocumentDownloading(received: received, total: total));
          },
        ),
      );
      final listening = files.listen(
        (file) {
          isShown = true;
          states.add(DocumentReady(name: file.name, bytes: file.bytes));
        },
        onError: states.addError,
        onDone: states.close,
      );
      // Not waited for: it ends only with the download.
      states.onCancel = () => unawaited(listening.cancel());
    };
    return states.stream;
  }

  /// Deletes the file in the cache, so that it is downloaded again.
  Future<void> discard(int documentId) => _cache.delete(_kind, documentId);
}
