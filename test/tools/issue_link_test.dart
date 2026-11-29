import 'package:flutter_test/flutter_test.dart';

import '../../tools/issue_link.dart';

void main() {
  for (final text in [
    'Closes #12',
    'fixes: #12',
    'This resolved #12.',
    'Part of #12',
    'Refs #12',
  ]) {
    test('finds the issue in "$text"', () {
      expect(linkedIssue(text), 12);
    });
  }

  for (final text in [
    '',
    'Closes #',
    'See #12',
    'encloses #12',
    'Closes #12abc',
    '<!-- Closes #12 -->',
    '<!--\nCloses #12\n-->\nNothing else',
  ]) {
    test('finds no issue in "${text.replaceAll('\n', r'\n')}"', () {
      expect(linkedIssue(text), isNull);
    });
  }
}
