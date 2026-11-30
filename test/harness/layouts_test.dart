import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

import '../support/layouts.dart';

Widget _page(Widget child) => Scaffold(body: child);

void main() {
  group('a good page passes', () {
    testLayouts(
      () => _page(
        ListView(
          children: [
            Builder(builder: (c) => Text(AppLocalizations.of(c).appSubtitle)),
            const Text('anna'),
          ],
        ),
      ),
      content: {'anna'},
    );
  });

  final bad = {
    'an empty page': () => const Scaffold(),
    'text that is not localized': () => _page(const Text('Missed')),
    'too little room': () => _page(
      Row(
        children: [
          Builder(builder: (c) => Text(AppLocalizations.of(c).appSubtitle)),
          const SizedBox(width: 300),
        ],
      ),
    ),
    'a button without a label': () => _page(
      Center(
        child: IconButton(onPressed: () {}, icon: const Icon(Icons.abc)),
      ),
    ),
    'a button that is too small': () => _page(
      Center(
        child: Semantics(
          label: '[x]',
          button: true,
          child: GestureDetector(
            onTap: () {},
            child: const SizedBox(width: 20, height: 20),
          ),
        ),
      ),
    ),
    'text that is hard to see': () => const Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Text(
          '[pale]',
          style: TextStyle(color: Color(0xFFEEEEEE), fontSize: 20),
        ),
      ),
    ),
  };
  for (final MapEntry(key: problem, value: page) in bad.entries) {
    testWidgets('finds $problem', (tester) async {
      Object? found;
      for (final layout in layouts) {
        try {
          await checkLayout(tester, layout, page);
        } on TestFailure catch (failure) {
          found = failure;
        }
      }
      expect(found, isNotNull);
    });
  }
}
