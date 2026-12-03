import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/presentation/link_dialog.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

void main() {
  late List<Uri> opened;
  late bool canOpen;
  late List<String> copied;

  setUp(() {
    opened = [];
    canOpen = true;
    copied = [];
  });

  Widget page(String address) => Scaffold(
    body: Consumer(
      builder: (context, ref, _) => TextButton(
        onPressed: () => openLink(context, ref, Uri.parse(address)),
        child: const Text('Link'),
      ),
    ),
  );

  Future<void> pump(WidgetTester tester, String address) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpApp(
      page(address),
      overrides: [
        linkLauncherProvider.overrideWithValue((address) async {
          opened.add(address);
          return canOpen;
        }),
      ],
    );
    await tester.tap(find.text('Link'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the site on its own, and the rest below', (tester) async {
    await pump(tester, 'https://docs.example.com/a/b?c=d');
    expect(find.text(_l10n.linkTitle), findsOneWidget);
    expect(find.text('docs.example.com'), findsOneWidget);
    expect(find.text('/a/b?c=d'), findsOneWidget);
    expect(find.text(_l10n.linkNotEncrypted), findsNothing);
  });

  testWidgets('opens nothing before the user agrees', (tester) async {
    await pump(tester, 'https://example.com/');
    expect(opened, isEmpty);
    await tester.tap(find.text(_l10n.linkOpen));
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse('https://example.com/')]);
    expect(find.text(_l10n.linkTitle), findsNothing);
  });

  testWidgets('cancel opens nothing', (tester) async {
    await pump(tester, 'https://example.com/');
    await tester.tap(find.text(_l10n.cancel));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(find.text(_l10n.linkTitle), findsNothing);
  });

  testWidgets('copies the address as it is', (tester) async {
    await pump(tester, 'https://example.com/a?b=c');
    await tester.tap(find.text(_l10n.linkCopy));
    await tester.pumpAndSettle();
    expect(copied, ['https://example.com/a?b=c']);
    expect(opened, isEmpty);
    expect(find.text(_l10n.linkCopied), findsOneWidget);
  });

  testWidgets('says when the address is not encrypted', (tester) async {
    await pump(tester, 'http://example.com/');
    expect(find.text(_l10n.linkNotEncrypted), findsOneWidget);
  });

  testWidgets('shows a name before the site apart, never as the site', (
    tester,
  ) async {
    await pump(tester, 'https://bank.example@other.example/login');
    expect(find.text('other.example'), findsOneWidget);
    expect(find.text('bank.example'), findsNothing);
    expect(find.text(_l10n.linkUserInfo('bank.example')), findsOneWidget);
  });

  testWidgets('shows letters of other scripts encoded', (tester) async {
    await pump(tester, 'https://pаypal.example/');
    expect(find.text('xn--pypal-4ve.example'), findsOneWidget);
  });

  testWidgets('shows a mail with what it fills in', (tester) async {
    await pump(tester, 'mailto:office@example.com?subject=Bill&body=Hello');
    expect(find.text(_l10n.linkMailTitle), findsOneWidget);
    expect(find.text('office@example.com'), findsOneWidget);
    expect(find.text('Bill'), findsOneWidget);
    expect(find.text('Hello'), findsOneWidget);
  });

  testWidgets('shows a phone number', (tester) async {
    await pump(tester, 'tel:+41445550100');
    expect(find.text(_l10n.linkPhoneTitle), findsOneWidget);
    expect(find.text('+41445550100'), findsOneWidget);
  });

  for (final address in ['file:///etc/passwd', 'javascript:alert(1)']) {
    testWidgets('refuses $address, and says so', (tester) async {
      await pump(tester, address);
      expect(find.text(_l10n.linkTitle), findsNothing);
      expect(find.text(_l10n.linkRefused), findsOneWidget);
      expect(opened, isEmpty);
    });
  }

  testWidgets('says when no app can open it', (tester) async {
    canOpen = false;
    await pump(tester, 'https://example.com/');
    await tester.tap(find.text(_l10n.linkOpen));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.linkNoApp), findsOneWidget);
  });

  testWidgets('a long address can be read completely', (tester) async {
    final long = 'https://example.com/${'segment/' * 40}end';
    await pump(tester, long);
    final rest = tester.widget<Text>(find.textContaining('segment/segment'));
    expect(rest.maxLines, isNull);
    expect(rest.overflow, isNull);
    expect(tester.takeException(), isNull);
  });

  testLayouts(
    () => page('https://bank.example@docs.example.com/a?b=c'),
    overrides: () => [
      linkLauncherProvider.overrideWithValue((_) async => true),
    ],
    open: (tester) async {
      await tester.tap(find.text('Link'));
      await tester.pumpAndSettle();
    },
    content: {'Link', 'docs.example.com', '/a?b=c'},
  );
}
