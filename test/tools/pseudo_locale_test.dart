import 'package:flutter_test/flutter_test.dart';

import '../../tools/pseudo_locale.dart';

void main() {
  group('pseudoMessage', () {
    test('accents, lengthens and brackets text', () {
      final result = pseudoMessage('Documents');

      expect(result, startsWith('['));
      expect(result, endsWith(']'));
      expect(result, isNot(contains('Documents')));
      expect(result.length, greaterThan('Documents'.length * 1.3));
    });

    test('keeps placeholders', () {
      expect(pseudoMessage('Hello {name}'), contains('{name}'));
    });

    test('keeps plural syntax and changes its text', () {
      final result = pseudoMessage(
        '{count, plural, =1{One document} other{{count} documents}}',
      );

      expect(result, contains('{count, plural, =1{'));
      expect(result, contains('other{{count} '));
      expect(result, isNot(contains('document')));
    });

    test('keeps select syntax', () {
      final result = pseudoMessage('{kind, select, pdf{File} other{Item}}');

      expect(result, contains('{kind, select, pdf{'));
      expect(result, isNot(contains('File')));
    });

    test('leaves an empty message alone', () {
      expect(pseudoMessage(''), '');
    });
  });

  test('pseudoArb translates messages and drops their descriptions', () {
    final arb = pseudoArb({
      '@@locale': 'en',
      'title': 'Title',
      '@title': {'description': 'A title'},
    });

    expect(arb.keys, ['@@locale', 'title']);
    expect(arb['@@locale'], 'en_XA');
    expect(arb['title'], pseudoMessage('Title'));
  });

  group('pseudoClass', () {
    test('takes the pseudo class out of the generated file', () {
      const generated =
          'class AppLocalizationsEn extends AppLocalizations {}\n'
          '/// The translations.\n'
          'class AppLocalizationsEnXa extends AppLocalizationsEn {\n}\n';

      expect(
        pseudoClass(generated),
        'class AppLocalizationsEnXa extends AppLocalizationsEn {\n}\n',
      );
    });

    test('fails when the generator output has changed', () {
      expect(() => pseudoClass('class Other {}'), throwsFormatException);
    });
  });
}
