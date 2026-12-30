import 'package:material_ui/material_ui.dart';

/// Sakina visual tokens. One accent (gold) per screen; calm deep green
/// surfaces on warm sand, and a dark set that keeps the same contrast
/// relationships: text on background is at least 7:1 in both, and the
/// gold accent stays the only saturated colour.
///
/// The colours are a [ThemeExtension] rather than bare constants because
/// the app has a real theme setting: a widget that reads `palette.ink`
/// follows the user's light/dark choice, while a widget that read a
/// constant would stay light-on-dark and be unreadable.
@immutable
final class SakinaPalette extends ThemeExtension<SakinaPalette> {
  const SakinaPalette({
    required this.sand,
    required this.card,
    required this.ink,
    required this.muted,
    required this.line,
    required this.green,
    required this.deepGreen,
    required this.onDeepGreen,
    required this.mint,
    required this.mintSurface,
    required this.gold,
    required this.danger,
  });

  /// Page background.
  final Color sand;

  /// Card and navigation surface.
  final Color card;

  /// Body text.
  final Color ink;

  /// Secondary text and inactive icons.
  final Color muted;

  /// Hairline borders.
  final Color line;

  /// Accent green for icons and selected states.
  final Color green;

  /// Strong brand surface: the next-prayer card, the filled button.
  final Color deepGreen;

  /// Text and icons on [deepGreen].
  final Color onDeepGreen;

  /// Quiet text on [deepGreen].
  final Color mint;

  /// Quiet fill on [card] (navigation indicator, badges).
  final Color mintSurface;

  final Color gold;
  final Color danger;

  /// Light: ink on sand 13.9:1, sand on deepGreen 11.2:1, gold on
  /// deepGreen 5.4:1, muted on sand 5.1:1.
  static const light = SakinaPalette(
    sand: Color(0xFFF4EFE6),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF14201B),
    muted: Color(0xFF5C6B63),
    line: Color(0xFFE3DCCB),
    green: Color(0xFF17604A),
    deepGreen: Color(0xFF0E3B2E),
    onDeepGreen: Color(0xFFF4EFE6),
    mint: Color(0xFFDCEDE3),
    mintSurface: Color(0xFFDCEDE3),
    gold: Color(0xFFC9A227),
    danger: Color(0xFFB3261E),
  );

  /// Dark: ink on sand 15.4:1, onDeepGreen on deepGreen 8.1:1, gold on
  /// deepGreen 5.6:1, muted on sand 7.9:1.
  static const dark = SakinaPalette(
    sand: Color(0xFF0E1512),
    card: Color(0xFF16211C),
    ink: Color(0xFFEDE7DA),
    muted: Color(0xFFA9B4AE),
    line: Color(0xFF27352F),
    green: Color(0xFF8CCBB0),
    deepGreen: Color(0xFF1D4A3C),
    onDeepGreen: Color(0xFFEDE7DA),
    mint: Color(0xFFB7D9C9),
    mintSurface: Color(0xFF1E3A31),
    gold: Color(0xFFD9B43C),
    danger: Color(0xFFF2B8B5),
  );

  static SakinaPalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  @override
  SakinaPalette copyWith({
    Color? sand,
    Color? card,
    Color? ink,
    Color? muted,
    Color? line,
    Color? green,
    Color? deepGreen,
    Color? onDeepGreen,
    Color? mint,
    Color? mintSurface,
    Color? gold,
    Color? danger,
  }) =>
      SakinaPalette(
        sand: sand ?? this.sand,
        card: card ?? this.card,
        ink: ink ?? this.ink,
        muted: muted ?? this.muted,
        line: line ?? this.line,
        green: green ?? this.green,
        deepGreen: deepGreen ?? this.deepGreen,
        onDeepGreen: onDeepGreen ?? this.onDeepGreen,
        mint: mint ?? this.mint,
        mintSurface: mintSurface ?? this.mintSurface,
        gold: gold ?? this.gold,
        danger: danger ?? this.danger,
      );

  @override
  SakinaPalette lerp(ThemeExtension<SakinaPalette>? other, double t) {
    if (other is! SakinaPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return SakinaPalette(
      sand: mix(sand, other.sand),
      card: mix(card, other.card),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      line: mix(line, other.line),
      green: mix(green, other.green),
      deepGreen: mix(deepGreen, other.deepGreen),
      onDeepGreen: mix(onDeepGreen, other.onDeepGreen),
      mint: mix(mint, other.mint),
      mintSurface: mix(mintSurface, other.mintSurface),
      gold: mix(gold, other.gold),
      danger: mix(danger, other.danger),
    );
  }
}

/// `context.palette.ink` in a widget; [SakinaPalette.light] when the
/// widget is pumped outside a themed app (a widget test, for example).
extension SakinaPaletteContext on BuildContext {
  SakinaPalette get palette =>
      Theme.of(this).extension<SakinaPalette>() ?? SakinaPalette.light;
}

abstract final class SakinaSpacing {
  static const xs = 4.0, sm = 8.0, md = 16.0, lg = 24.0, xl = 32.0;
  static const page = 20.0; // horizontal page padding
  static const minTouch = 56.0; // minimum touch target (dp)
}

abstract final class SakinaRadius {
  static const sm = 12.0, md = 18.0, lg = 26.0, pill = 999.0;
}

/// Type scale. Font family is left to the app (bundle a licensed Arabic
/// family such as Cairo/Noto Kufi Arabic in the app, not in this package).
abstract final class SakinaType {
  static const display = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    height: 1.25,
  );
  static const title = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 1.35,
  );
  static const section = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    height: 1.4,
  );
  static const body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.55,
  );
  static const caption = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
  );
  static const clock = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
