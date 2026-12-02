@Tags(['contract'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../tools/src/paperless_api.dart';
import '../tools/src/synthetic_pdf.dart';
import 'support/server.dart';

void main() {
  test('a document can be uploaded, changed and deleted', () async {
    final id = await adminApi.upload(
      'contract-test.pdf',
      buildPdf(
        title: 'Contract test',
        pages: [
          ['Uploaded by a contract test.'],
        ],
      ),
      fields: {
        'title': ['Uploaded'],
      },
    );
    final path = 'documents/$id/';
    final created = expectStatus(await adminApi.get(path), 200);
    expect(created.object['title'], 'Uploaded');

    expectStatus(await adminApi.patch(path, {'title': 'Changed'}), 200);
    final changed = expectStatus(await adminApi.get(path), 200);
    expect(changed.object['title'], 'Changed');

    expect((await adminApi.delete(path)).status, 204);
    expect((await adminApi.get(path)).status, 404);
  }, timeout: uploadTimeout);
}
