import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_recitations/sakina_recitations.dart';

void main() {
  test('the eight requested reciters, in order, all Hafs murattal', () {
    expect(kReciters.map((reciter) => reciter.nameAr).toList(), <String>[
      'عبد الباسط عبد الصمد',
      'محمد صديق المنشاوي',
      'محمود خليل الحصري',
      'مصطفى إسماعيل',
      'ماهر المعيقلي',
      'عبد الرحمن السديس',
      'أحمد العجمي',
      'ياسر الدوسري',
    ]);
    for (final reciter in kReciters) {
      expect(reciter.recitationCode, startsWith('${reciter.code}/r'));
      expect(reciter.style, 'murattal');
      expect(reciter.styleAr, 'مرتل');
      expect(reciter.surahCount, 114);
      expect(reciter.nameLatin, isNotEmpty);
    }
    expect(
      kReciters.map((reciter) => reciter.recitationCode).toSet(),
      hasLength(kReciters.length),
      reason: 'two entries pointing at the same recitation would show twice',
    );
  });

  test('the 114 sura names are the mushaf names', () {
    expect(kSurahNames, hasLength(114));
    expect(kSurahNames.first, 'الفاتحة');
    expect(kSurahNames[1], 'البقرة');
    expect(kSurahNames[35], 'يس');
    expect(kSurahNames[111], 'الإخلاص');
    expect(kSurahNames.last, 'الناس');
    expect(kSurahNames.toSet(), hasLength(114));
  });

  test('sura lookups stay inside the mushaf', () {
    expect(surahName(1), 'الفاتحة');
    expect(surahName(114), 'الناس');
    expect(surahName(0), isEmpty);
    expect(surahName(115), isEmpty);
    expect(surahLabel(36), 'سورة يس');
    expect(surahLabel(200), 'سورة 200');
  });

  test('byte sizes read in the units a reader recognises', () {
    expect(formatBytes(512), '512 بايت');
    expect(formatBytes(188417), '184 ك.ب');
    expect(formatBytes(3488414), '3.3 ميجا');
    expect(formatBytes(45 * 1024 * 1024), '45 ميجا');
    expect(formatBytes(2 * 1024 * 1024 * 1024), '2.0 جيجا');
  });

  test('playback time is minutes:seconds, and hours when it has them', () {
    expect(formatPlayback(Duration.zero), '0:00');
    expect(formatPlayback(const Duration(minutes: 3, seconds: 45)), '3:45');
    expect(formatPlayback(const Duration(seconds: 5)), '0:05');
    expect(
      formatPlayback(const Duration(hours: 1, minutes: 2, seconds: 5)),
      '1:02:05',
    );
  });
}
