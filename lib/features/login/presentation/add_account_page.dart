import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/login/presentation/login_form.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// A login to another account. Going back cancels it.
class AddAccountPage extends StatelessWidget {
  const AddAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).addAccount)),
      body: ListView(children: [LoginForm(onDone: () => _close(context))]),
    );
  }

  void _close(BuildContext context) {
    // The router may have left this already. It has not when the login was to
    // the account in use.
    if (ModalRoute.of(context)?.isActive ?? false) Navigator.pop(context);
  }
}
