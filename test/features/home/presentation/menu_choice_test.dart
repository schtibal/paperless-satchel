import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/home/presentation/menu_choice.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';

void main() {
  test('each choice is a change, also of the same entry', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final heard = <MenuChoice?>[];
    container.listen(menuChoiceProvider, (_, choice) => heard.add(choice));

    container.read(menuChoiceProvider.notifier)
      ..choose(MenuEntry.documents)
      ..choose(MenuEntry.documents)
      ..choose(MenuEntry.tags);

    expect(heard, [
      (entry: MenuEntry.documents, number: 1),
      (entry: MenuEntry.documents, number: 2),
      (entry: MenuEntry.tags, number: 3),
    ]);
  });
}
