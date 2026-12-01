import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/text/fold.dart';

void main() {
  for (final (text, folded) in [
    ('', ''),
    ('Northwind 24', 'northwind 24'),
    ('Müller', 'muller'),
    ('MÜLLER', 'muller'),
    ('Émile', 'emile'),
    ('Ångström', 'angstrom'),
    ('Øst', 'ost'),
    ('Łódź', 'lodz'),
    ('Đuro', 'duro'),
    ('Straße', 'strasse'),
    ('STRASSE', 'strasse'),
    ('STRAẞE', 'strasse'),
    ('Æther œuvre', 'aether oeuvre'),
    ('İstanbul', 'istanbul'),
    ('ISTANBUL', 'istanbul'),
    ('Ễ', 'e'),
    ('Ελλάς', 'ελλασ'),
    ('Ёлка Йод', 'елка иод'),
  ]) {
    test('$text becomes $folded', () => expect(fold(text), folded));
  }

  test('letters and their marks can be separate characters', () {
    expect(fold('Müller'), 'muller');
  });

  test('other scripts stay as they are', () {
    expect(fold('領収書 がぎぐ رسالة'), '領収書 がぎぐ رسالة');
  });
}
