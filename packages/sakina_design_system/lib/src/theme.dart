import 'package:material_ui/material_ui.dart';
import 'tokens.dart';

ThemeData sakinaTheme({Brightness brightness = Brightness.light}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: SakinaColors.green,
    brightness: brightness,
  ).copyWith(
    primary: SakinaColors.deepGreen,
    secondary: SakinaColors.gold,
    surface: SakinaColors.sand,
    onSurface: SakinaColors.ink,
    error: SakinaColors.danger,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: SakinaColors.sand,
    cardTheme: CardThemeData(
      color: SakinaColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SakinaRadius.md),
        side: const BorderSide(color: SakinaColors.line),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: SakinaColors.card,
      indicatorColor: SakinaColors.mint,
      labelTextStyle: WidgetStateProperty.all(SakinaType.caption),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: SakinaColors.deepGreen,
        foregroundColor: SakinaColors.sand,
        minimumSize: const Size.fromHeight(SakinaSpacing.minTouch),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SakinaRadius.md),
        ),
        textStyle: SakinaType.section,
      ),
    ),
  );
}
