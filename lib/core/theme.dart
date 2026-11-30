import 'package:material_ui/material_ui.dart';

/// The brown of the satchel in the app icon.
const _seed = Color(0xFF7A4B2B);

ThemeData appTheme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: brightness),
);
