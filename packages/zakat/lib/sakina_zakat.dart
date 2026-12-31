/// SAKINA's zakat calculator.
///
/// Pure arithmetic on numbers the person types, plus the screen that shows
/// them. No price feed, no stored wealth, no network: the gold price is a
/// field, not a guess, and nothing typed here is kept after the screen
/// closes.
library sakina_zakat;

export 'src/calculator.dart';
export 'src/screens.dart';
