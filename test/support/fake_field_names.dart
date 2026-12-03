import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/features/documents/domain/field_names.dart';
import 'package:paperless_satchel/features/documents/presentation/field_names_provider.dart';

/// Has the names that a test gives it, and asks no server.
class FakeFieldNames extends FieldNamesNotifier {
  FakeFieldNames(super.accountId, this._names);

  final FieldNames _names;

  int refreshes = 0;

  @override
  FieldNames build() => _names;

  @override
  Future<void> refresh() async => refreshes++;
}

/// The names of every account.
Override fieldNamesOverride([FieldNames names = const FieldNames()]) =>
    fieldNamesNotifierProvider.overrideWith2(
      (accountId) => FakeFieldNames(accountId, names),
    );
