import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The app's theme for [brightness]. Both themes come from one function
/// so the light and dark palettes cannot drift apart, and the palette
/// travels with the theme as a [SakinaPalette] extension so widgets read
/// the colours of the theme that is actually showing.
ThemeData sakinaTheme({Brightness brightness = Brightness.light}) {
  final palette = SakinaPalette.of(brightness);
  final scheme = ColorScheme.fromSeed(
    seedColor: palette.green,
    brightness: brightness,
  ).copyWith(
    primary: palette.deepGreen,
    onPrimary: palette.onDeepGreen,
    secondary: palette.gold,
    surface: palette.card,
    onSurface: palette.ink,
    error: palette.danger,
  );
  return ThemeData(
    useMaterial3: true,
    // Latin punctuation and symbols (° … ( ) / v) live in the Latin face, not
    // in the Arabic one. On a phone the platform resolves that on its own; this
    // names the same fallback so a renderer with only these fonts (the store
    // screenshot harness) draws the glyph instead of a box.
    fontFamilyFallback: const <String>['Roboto', 'RobotoLatin'],
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.sand,
    extensions: <ThemeExtension<dynamic>>[palette],
    cardTheme: CardThemeData(
      color: palette.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SakinaRadius.md),
        side: BorderSide(color: palette.line),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.sand,
      foregroundColor: palette.ink,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.card,
      indicatorColor: palette.mintSurface,
      labelTextStyle: WidgetStatePropertyAll(
        SakinaType.caption.copyWith(color: palette.ink),
      ),
    ),
    listTileTheme: ListTileThemeData(
      textColor: palette.ink,
      iconColor: palette.green,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.onDeepGreen
            : palette.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.deepGreen
            : palette.line,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.deepGreen,
        foregroundColor: palette.onDeepGreen,
        minimumSize: const Size.fromHeight(SakinaSpacing.minTouch),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SakinaRadius.md),
        ),
        // The same fallback the text theme names: a style passed here
        // replaces the theme's, and without it a button label is the one
        // place on the page that loses the Latin face for «( ) %» and the
        // like.
        textStyle: SakinaType.section.copyWith(
          fontFamilyFallback: const <String>['Roboto', 'RobotoLatin'],
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: palette.deepGreen,
      contentTextStyle: SakinaType.body.copyWith(color: palette.onDeepGreen),
    ),
    dividerTheme: DividerThemeData(color: palette.line, space: 1),
  );
}
