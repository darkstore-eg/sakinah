/// Arabic text normalisation for search only.
///
/// This never touches the stored text: [Hadith.arabicText] is displayed
/// exactly as the source gave it. Normalisation exists so a reader who types
/// «صحيح» without diacritics still finds «صَحِيح», and so an alef written
/// with a hamza matches a bare alef.
library;

const int _tatweel = 0x0640;
const int _alefMaksura = 0x0649;
const int _taMarbuta = 0x0629;
const int _alef = 0x0627;

/// Diacritics and Quranic annotation marks that carry no search value.
bool _isMark(int code) =>
    (code >= 0x0610 && code <= 0x061A) ||
    (code >= 0x064B && code <= 0x065F) ||
    code == 0x0670 ||
    (code >= 0x06D6 && code <= 0x06ED) ||
    (code >= 0x08D3 && code <= 0x08FF) ||
    code == 0xFEFF;

int? _foldLetter(int code) => switch (code) {
  0x0622 || 0x0623 || 0x0625 || 0x0671 => _alef, // آ أ إ ٱ
  0x0624 => 0x0648, // ؤ -> و
  0x0626 => 0x064A, // ئ -> ي
  _alefMaksura => 0x064A, // ى -> ي
  _taMarbuta => 0x0647, // ة -> ه
  _ => null,
};

int? _foldDigit(int code) {
  if (code >= 0x0660 && code <= 0x0669) return 0x30 + (code - 0x0660);
  if (code >= 0x06F0 && code <= 0x06F9) return 0x30 + (code - 0x06F0);
  return null;
}

/// Lower-cased, diacritic-free, letter-folded form used for matching.
String normalizeArabic(String input) {
  final out = StringBuffer();
  var lastWasSpace = true;
  for (final code in input.runes) {
    if (code == _tatweel || _isMark(code)) continue;
    final folded = _foldDigit(code) ?? _foldLetter(code) ?? code;
    if (folded == 0x20 || folded == 0x09 || folded == 0x0A || folded == 0x0D) {
      if (!lastWasSpace) {
        out.writeCharCode(0x20);
        lastWasSpace = true;
      }
      continue;
    }
    out.writeCharCode(folded);
    lastWasSpace = false;
  }
  return out.toString().trim().toLowerCase();
}

/// Search tokens: normalised, split on whitespace, duplicates dropped.
List<String> searchTokens(String input) {
  final tokens = <String>[];
  for (final token in normalizeArabic(input).split(' ')) {
    if (token.isNotEmpty && !tokens.contains(token)) tokens.add(token);
  }
  return tokens;
}
