import 'package:flutter_test/flutter_test.dart';

import '../support/text_rules.dart';

List<String> _found(String expression) => [
  for (final violation in checkText('lib/page.dart', 'final w = $expression;'))
    violation.detail,
];

void main() {
  for (final expression in [
    "Text('Hello')",
    "const Text('Hello')",
    "const [Text('Hello')]",
    "SelectableText('Hello')",
    "Text.rich(TextSpan(text: 'Hello'))",
    "TextSpan(text: 'Hello')",
    "IconButton(tooltip: 'Hello')",
    "InputDecoration(labelText: 'Hello', icon: x)",
    "InputDecoration(hintText: 'Hello')",
    "Semantics(label: 'Hello')",
    "MaterialApp(title: 'Hello')",
    "Text(ok ? 'Hello' : l10n.other)",
    "Text(name ?? 'Hello')",
    "Text(('Hello'))",
    "Text('Hel' 'lo')",
    "Text('Überschrift')",
    r"Text('$count documents')",
    r"Text('${l10n.first} ${l10n.second}')",
    'Text(l10n.first + l10n.second)',
    "Text(l10n.first + ' ' + l10n.second)",
  ]) {
    test('finds $expression', () {
      expect(_found(expression), hasLength(1));
    });
  }

  for (final expression in [
    'Text(l10n.hello)',
    'Text(document.title)',
    "Text('')",
    "Text('•')",
    "Text(format('yMd'))",
    "Image.asset('assets/logo.png')",
    "Key('hello')",
    "Uri.parse('https://example.com')",
    'IconButton(tooltip: l10n.hello)',
    'SizedBox(width: 1 + 2)',
  ]) {
    test('allows $expression', () {
      expect(_found(expression), isEmpty);
    });
  }

  test('a violation names the file and line', () {
    final violation = checkText(
      'lib/page.dart',
      "final a = 1;\nfinal b = Text('Hello');",
    ).single;

    expect('$violation', contains('lib/page.dart:2'));
  });
}
