import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: const [AccountMenuButton()],
      ),
      body: Center(child: Text(l10n.appSubtitle, textAlign: TextAlign.center)),
    );
  }
}
