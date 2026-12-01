import 'package:equatable/equatable.dart';

/// Which documents a list shows.
class DocumentsQuery extends Equatable {
  const DocumentsQuery(this.accountId, {this.correspondentId});

  final String accountId;

  /// Only documents of this correspondent.
  final int? correspondentId;

  DocumentsQuery copyWith({String? accountId, int? correspondentId}) =>
      DocumentsQuery(
        accountId ?? this.accountId,
        correspondentId: correspondentId ?? this.correspondentId,
      );

  @override
  List<Object?> get props => [accountId, correspondentId];
}
