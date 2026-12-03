import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/saved_views/presentation/view_icons.dart';

import '../../../support/schema_samples.dart';

void main() {
  final names = [
    for (final name in readSchema('IconEnum')['enum']! as List<Object?>)
      name! as String,
  ];
  final funnel = viewIcon('funnel');

  test('the server has the icons of 3.5.1', () {
    expect(names, hasLength(57));
  });

  test('every icon of the server has its own', () {
    final icons = {for (final name in names) name: viewIcon(name)};
    for (final MapEntry(key: name, value: icon) in icons.entries) {
      if (name != 'funnel') expect(icon, isNot(funnel), reason: name);
    }
    expect(icons.values.toSet(), hasLength(57));
  });

  test('a funnel if there is none, or one that is not known', () {
    expect(funnel, Icons.filter_alt_outlined);
    expect(viewIcon(null), funnel);
    expect(viewIcon(''), funnel);
    expect(viewIcon('rocket'), funnel);
  });
}
