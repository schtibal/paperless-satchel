import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';

/// An entry that the user chose in the main menu, and for saved views which
/// [view]. [number] counts the choices, so that choosing the same entry again
/// is a change too.
typedef MenuChoice = ({MenuEntry entry, int? view, int number});

/// The entry chosen last, for pages that do something when they are chosen
/// while they are shown. Null before the first choice.
final menuChoiceProvider = NotifierProvider<MenuChoiceNotifier, MenuChoice?>(
  MenuChoiceNotifier.new,
);

class MenuChoiceNotifier extends Notifier<MenuChoice?> {
  @override
  MenuChoice? build() => null;

  void choose(MenuEntry entry, {int? view}) =>
      state = (entry: entry, view: view, number: (state?.number ?? 0) + 1);
}
