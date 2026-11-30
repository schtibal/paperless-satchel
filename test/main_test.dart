import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/main.dart' as app;

void main() {
  // Riverpod would try failed requests again unless told otherwise.
  testWidgets('providers do not retry', (tester) async {
    app.main();
    await tester.pump();

    final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
    expect(scope.retry!(0, Exception()), isNull);
  });
}
