import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/search/domain/matching.dart';

void main() {
  group('a search', () {
    for (final (input, text) in [
      ('', null),
      ('ab', null),
      ('abc', 'abc'),
      (' ab ', null),
      ('  abc d ', 'abc d'),
      ('領収書', '領収書'),
      // Two characters, of which each is two code units.
      ('🙂🙂', null),
      ('a b', 'a b'),
    ]) {
      test('for "$input" is for $text', () {
        expect(searchText(input), text);
      });
    }
  });

  group('names', () {
    const names = {
      1: 'Zoë Müller',
      2: 'Café Müller & Söhne',
      3: 'MULLERSON',
      4: 'Miller',
      5: 'muller',
      6: 'Muller',
      7: 'Muller',
    };

    List<int> found(String text) => matchingNames(
      names.keys,
      text,
      nameOf: (id) => names[id]!,
      idOf: (id) => id,
    );

    test('match without case and diacritics, in order', () {
      expect(found('muller'), [2, 6, 7, 5, 3, 1]);
      expect(found('MÜLLER'), [2, 6, 7, 5, 3, 1]);
    });

    test('match inside words and over spaces', () {
      expect(found('ller & s'), [2]);
      expect(found('iller'), [4]);
    });

    test('that do not match are left out', () {
      expect(found('meller'), isEmpty);
    });
  });
}
