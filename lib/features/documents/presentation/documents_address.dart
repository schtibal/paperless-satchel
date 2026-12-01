import 'package:equatable/equatable.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';

const _tag = 'tag';
const _correspondent = 'correspondent';
const _text = 'text';
const _found = 'found';

/// Where a list of documents is in the app.
class DocumentsAddress extends Equatable {
  const DocumentsAddress(this.query, {this.belowCorrespondents = false});

  final DocumentsQuery query;

  /// Whether it was opened from the list of correspondents.
  final bool belowCorrespondents;

  /// The one that [parameters] are of. Null if they say nothing.
  static DocumentsAddress? matching(
    String accountId,
    Map<String, String> parameters,
  ) {
    final text = parameters[_text];
    final query = DocumentsQuery(
      accountId,
      tagId: int.tryParse(parameters[_tag] ?? ''),
      correspondentId: int.tryParse(parameters[_correspondent] ?? ''),
      text: text == null || text.isEmpty ? null : text,
    );
    return query.isFiltered ? DocumentsAddress(query) : null;
  }

  /// The list itself.
  String get path => _address('', const {});

  /// The page before it. Null for the first page of the account.
  String? get parent {
    if (!query.isFiltered) return null;
    return belowCorrespondents
        ? AppPaths.menuEntry(query.accountId, AppPaths.correspondents)
        : AppPaths.home(query.accountId);
  }

  /// A document, opened from the list, or from what a search above it [found].
  String document(int documentId, {String? found}) =>
      _address('/${AppPaths.documents}/$documentId', {_found: ?found});

  /// What a search was for that found the document at [uri], if one did.
  static String? foundIn(Uri uri) => uri.queryParameters[_found];

  String _address(String below, Map<String, String> more) {
    final home = AppPaths.home(query.accountId);
    final correspondentId = query.correspondentId;
    final String path;
    var parameters = more;
    if (!query.isFiltered) {
      path = home;
    } else if (belowCorrespondents && correspondentId != null) {
      path = AppPaths.correspondent(query.accountId, correspondentId);
    } else {
      path = '$home/${AppPaths.matching}';
      parameters = {
        if (query.tagId case final id?) _tag: '$id',
        if (correspondentId != null) _correspondent: '$correspondentId',
        _text: ?query.text,
        ...more,
      };
    }
    return Uri(
      path: '$path$below',
      queryParameters: parameters.isEmpty ? null : parameters,
    ).toString();
  }

  @override
  List<Object?> get props => [query, belowCorrespondents];

  // What is searched for stays out of logs.
  @override
  bool get stringify => false;
}
