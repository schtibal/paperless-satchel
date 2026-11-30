import 'package:material_ui/material_ui.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:paperless_satchel/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('starts and asks for a login', (tester) async {
    app.main();

    // Files and secure storage take real time.
    final login = find.widgetWithText(AppBar, 'Log in');
    for (var i = 0; i < 100 && login.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(login, findsOneWidget);
  });
}
