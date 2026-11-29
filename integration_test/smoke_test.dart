import 'package:material_ui/material_ui.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:paperless_satchel/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('starts and shows the home page', (tester) async {
    app.main();
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Paperless Satchel'), findsOneWidget);
  });
}
