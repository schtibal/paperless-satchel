import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/paper.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail_provider.dart';

/// The first page of a document in small, or empty paper while there is none.
class Thumbnail extends ConsumerWidget {
  const Thumbnail({required this.accountId, required this.document, super.key});

  final String accountId;
  final DocumentSummary document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref
        .watch(
          thumbnailProvider((
            accountId: accountId,
            documentId: document.id,
            modified: document.modified,
          )),
        )
        .value;
    if (bytes == null) return const Paper();

    return Paper(
      child: LayoutBuilder(
        builder: (context, constraints) => Image.memory(
          bytes,
          fit: BoxFit.contain,
          // As large as it is shown, to save memory.
          cacheWidth:
              (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                  .ceil(),
          // The title says what it is.
          excludeFromSemantics: true,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}
