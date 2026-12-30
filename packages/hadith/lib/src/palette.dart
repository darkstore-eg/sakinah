import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

/// The colours of the theme that is showing.
///
/// One helper for this package so every screen reads the user's light/dark
/// choice the same way, instead of holding a constant that would stay light
/// on a dark background.
SakinaPalette paletteOf(BuildContext context) => context.palette;
