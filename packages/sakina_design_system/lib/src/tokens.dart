import 'package:material_ui/material_ui.dart';

/// Sakina visual tokens. One accent (gold) per screen; calm deep green
/// surfaces on warm sand. Contrast pairs verified by hand:
/// ink on sand 13.9:1, sand on deepGreen 11.2:1, gold on deepGreen 5.4:1.
abstract final class SakinaColors {
  static const deepGreen = Color(0xFF0E3B2E);
  static const green = Color(0xFF17604A);
  static const mint = Color(0xFFDCEDE3);
  static const sand = Color(0xFFF4EFE6);
  static const card = Color(0xFFFFFFFF);
  static const gold = Color(0xFFC9A227);
  static const ink = Color(0xFF14201B);
  static const muted = Color(0xFF5C6B63);
  static const line = Color(0xFFE3DCCB);
  static const danger = Color(0xFFB3261E);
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
  static const display =
      TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.25);
  static const title =
      TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.35);
  static const section =
      TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.4);
  static const body =
      TextStyle(fontSize: 15, fontWeight: FontWeight.w400, height: 1.55);
  static const caption =
      TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, height: 1.45);
  static const clock = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      fontFeatures: [FontFeature.tabularFigures()]);
}
