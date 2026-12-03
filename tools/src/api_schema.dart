import 'dart:convert';
import 'dart:io';

import 'paperless_api.dart';

/// Where the parts of the schema that the app uses are kept.
const savedSchema = 'api_schema/paperless.json';

/// The schemas that DTOs are made from. Add one with the DTO that needs it.
const usedSchemas = [
  'Correspondent',
  'CustomField',
  'CustomFieldInstance',
  'DataTypeEnum',
  'Document',
  'DocumentType',
  'IconEnum',
  'PaginatedCorrespondentList',
  'PaginatedCustomFieldList',
  'PaginatedDocumentList',
  'PaginatedDocumentTypeList',
  'PaginatedSavedViewList',
  'PaginatedStoragePathList',
  'PaginatedTagList',
  'PaginatedUserList',
  'PaperlessAuthToken',
  'RuleTypeEnum',
  'SavedView',
  'SavedViewFilterRule',
  'StoragePath',
  'Tag',
  'User',
];

/// The OpenAPI description of the server at [url].
Future<Map<String, Object?>> serverSchema(Uri url) async {
  final client = directHttpClient();
  try {
    final request = await client.getUrl(url.replace(path: '/api/schema/'));
    request.followRedirects = false;
    request.headers.set('Accept', 'application/vnd.oai.openapi+json');
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('The schema was answered ${response.statusCode}');
    }
    return jsonDecode(text) as Map<String, Object?>;
  } finally {
    client.close(force: true);
  }
}

/// The [names] in the OpenAPI description [schema]. Throws if one is missing.
Map<String, Object?> extractSchema(
  Map<String, Object?> schema, {
  List<String> names = usedSchemas,
}) {
  final components = schema['components']! as Map<String, Object?>;
  final schemas = components['schemas']! as Map<String, Object?>;
  return {
    for (final name in names)
      name: schemas[name] ?? (throw StateError('There is no schema $name')),
  };
}

/// How [schema] is saved.
String schemaText(Map<String, Object?> schema) =>
    '${const JsonEncoder.withIndent('  ').convert(schema)}\n';
