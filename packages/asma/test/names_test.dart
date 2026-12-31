import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_asma/sakina_asma.dart';

/// The name without its vowel marks, so a comparison is about the letters.
String bare(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    // The Arabic diacritics sit between U+064B and U+0652.
    if (rune >= 0x064B && rune <= 0x0652) continue;
    if (rune == 0x0670 || rune == 0x0640) continue;
    buffer.write(char);
  }
  return buffer
      .toString()
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');
}

void main() {
  test('the list holds ninety-nine names, numbered 1..99', () {
    expect(kAsmaNames.length, 99);
    for (var i = 0; i < kAsmaNames.length; i++) {
      expect(kAsmaNames[i].index, i + 1);
    }
  });

  test('the first name is the one the narration opens with', () {
    expect(bare(kAsmaNames.first.nameAr), 'الله');
  });

  test('no name is repeated', () {
    final seen = kAsmaNames.map((name) => bare(name.nameAr)).toSet();
    expect(seen.length, kAsmaNames.length);
  });

  test('every name is a name, and nothing is written under it', () {
    for (final name in kAsmaNames) {
      expect(name.nameAr.trim(), isNotEmpty);
    }
  });

  test('the names the narration ends with are the ones it ends with', () {
    expect(bare(kAsmaNames[97].nameAr), 'الرشيد');
    expect(bare(kAsmaNames[98].nameAr), 'الصبور');
    // 82 and 83 are the two names the narration writes in more than one
    // word; the app keeps them as one name each, as the source does.
    expect(bare(kAsmaNames[83].nameAr), 'مالك الملك');
    expect(bare(kAsmaNames[84].nameAr), 'ذو الجلال والاكرام');
  });

  test('the source is named on the data, not left to the reader', () {
    expect(kAsmaSourceAr, contains('الترمذي'));
    expect(kAsmaSourceAr, contains('sunnah.com'));
    expect(kAsmaGradeAr, contains('بالضعف'));
    expect(kAsmaMeaningPendingAr, contains('مرجع متحقَّق'));
  });
}
