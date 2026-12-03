import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/domain/folded_pattern.dart';

/// The parts of [text] that [search] finds.
List<String> _found(String search, String text) => [
  for (final match in FoldedPattern(search).allMatches(text))
    text.substring(match.start, match.end),
];

void main() {
  test('ignores case', () {
    expect(_found('bill', 'A Bill and a BILL'), ['Bill', 'BILL']);
  });

  test('ignores diacritics, on both sides', () {
    expect(_found('muller', 'Herr Müller'), ['Müller']);
    expect(_found('müller', 'Herr Muller'), ['Muller']);
    expect(_found('creme brulee', 'Crème brûlée'), ['Crème brûlée']);
  });

  test('finds letters that become two', () {
    expect(_found('strasse', 'Hauptstraße 5'), ['straße']);
  });

  test('finds a phrase that continues on the next line', () {
    expect(_found('electricity bill', 'Your electricity\nbill for May'), [
      'electricity\nbill',
    ]);
    expect(_found('a b', 'a  \r\n  b'), ['a  \r\n  b']);
  });

  test('places matches in the original text, after letters that change '
      'length', () {
    const text = 'Æsop: ß and the end';
    final match = FoldedPattern('end').allMatches(text).single;
    expect(text.substring(match.start, match.end), 'end');
  });

  test('finds every match, from where it is asked to', () {
    expect(_found('ab', 'ab ab ab'), ['ab', 'ab', 'ab']);
    final matches = FoldedPattern('ab').allMatches('ab ab', 1);
    expect([for (final match in matches) match.start], [3]);
  });

  test('a search of only spaces finds nothing', () {
    expect(_found('  ', 'a b'), isEmpty);
    expect(_found('', 'a b'), isEmpty);
  });

  test('says whether there was text to search', () {
    final pattern = FoldedPattern('x');
    pattern.allMatches('  \n ').toList();
    expect(pattern.sawText, isFalse);
    pattern.allMatches('Page 1').toList();
    expect(pattern.sawText, isTrue);
  });

  test('is the same as another for the same text', () {
    expect(FoldedPattern('a'), FoldedPattern('a'));
    expect(FoldedPattern('a'), isNot(FoldedPattern('b')));
  });
}
