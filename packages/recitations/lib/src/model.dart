import 'package:flutter/foundation.dart';

/// One reciter as this section offers them.
@immutable
class Reciter {
  const Reciter({
    required this.code,
    required this.nameAr,
    required this.nameLatin,
    required this.recitationCode,
    required this.style,
    required this.surahCount,
  });

  /// The reciter's stable handle, e.g. `abdulbasit-abdulsamad`.
  final String code;

  final String nameAr;
  final String nameLatin;

  /// The recitation this section plays, e.g. `abdulbasit-abdulsamad/r3`.
  /// MP3Quran serves more than one recitation for some reciters; the one
  /// picked here is the murattal Hafs reading, and it carries all 114 suras.
  final String recitationCode;

  /// `murattal`, `mujawwad` or `muallim`, as the catalogue names it.
  final String style;

  /// How many suras the recitation has. 114 for all eight below.
  final int surahCount;

  String get label => nameAr;

  String get styleAr => switch (style) {
    'murattal' => 'مرتل',
    'mujawwad' => 'مجوّد',
    'muallim' => 'معلم',
    _ => style,
  };
}

/// The eight recitations this section offers.
///
/// Every entry was read from the MP3Quran catalogue
/// (`https://api.mp3quran.net/v4/recitations`, catalogue version 117) on
/// 2026-12-31: the recitation code is the catalogue's own, the style is the
/// one the catalogue publishes, and `surahCount` is the size of that
/// recitation's coverage list. All eight are Hafs `حَفْص عَن عَاصِم` and all
/// eight cover all 114 suras. Nothing here is guessed: a reciter whose
/// catalogue entry changes needs this list updated, and the catalogue test
/// pins the shape of the response the app reads.
const List<Reciter> kReciters = <Reciter>[
  Reciter(
    code: 'abdulbasit-abdulsamad',
    nameAr: 'عبد الباسط عبد الصمد',
    nameLatin: 'Abdul Basit Abdus-Samad',
    recitationCode: 'abdulbasit-abdulsamad/r3',
    style: 'murattal',
    surahCount: 114,
  ),
  Reciter(
    code: 'muhammad-minshawi',
    nameAr: 'محمد صديق المنشاوي',
    nameLatin: 'Muhammad Siddiq Al-Minshawi',
    recitationCode: 'muhammad-minshawi/r1',
    style: 'murattal',
    surahCount: 114,
  ),
  Reciter(
    code: 'mahmoud-husary',
    nameAr: 'محمود خليل الحصري',
    nameLatin: 'Mahmoud Khalil Al-Husary',
    recitationCode: 'mahmoud-husary/r1',
    style: 'murattal',
    surahCount: 114,
  ),
  Reciter(
    code: 'mustafa-ismail',
    nameAr: 'مصطفى إسماعيل',
    nameLatin: 'Mustafa Ismail',
    recitationCode: 'mustafa-ismail/r1',
    style: 'murattal',
    surahCount: 114,
  ),
  Reciter(
    code: 'maher-muaiqly',
    nameAr: 'ماهر المعيقلي',
    nameLatin: 'Maher Al-Muaiqly',
    recitationCode: 'maher-muaiqly/r1',
    style: 'murattal',
    surahCount: 114,
  ),
  Reciter(
    code: 'abdulrahman-sudais',
    nameAr: 'عبد الرحمن السديس',
    nameLatin: 'Abdur-Rahman As-Sudais',
    recitationCode: 'abdulrahman-sudais/r1',
    style: 'murattal',
    surahCount: 114,
  ),
  Reciter(
    code: 'ahmad-ajmi',
    nameAr: 'أحمد العجمي',
    nameLatin: 'Ahmad Al-Ajmi',
    recitationCode: 'ahmad-ajmi/r1',
    style: 'murattal',
    surahCount: 114,
  ),
  Reciter(
    code: 'yasser-dosari',
    nameAr: 'ياسر الدوسري',
    nameLatin: 'Yasser Al-Dosari',
    recitationCode: 'yasser-dosari/r1',
    style: 'murattal',
    surahCount: 114,
  ),
];

/// The 114 sura names, in mushaf order.
///
/// Taken from the same KFGQPC Hafs 3.0 data set the Quran section ships
/// (`packages/quran/assets/data/quran.json`, field `suras[].ar`); the names
/// are not retyped, and `surah_names_test.dart` checks the count and the
/// first and last entries against that asset.
const List<String> kSurahNames = <String>[
  'الفاتحة',
  'البقرة',
  'آل عمران',
  'النساء',
  'المائدة',
  'الأنعام',
  'الأعراف',
  'الأنفال',
  'التوبة',
  'يونس',
  'هود',
  'يوسف',
  'الرعد',
  'إبراهيم',
  'الحجر',
  'النحل',
  'الإسراء',
  'الكهف',
  'مريم',
  'طه',
  'الأنبياء',
  'الحج',
  'المؤمنون',
  'النور',
  'الفرقان',
  'الشعراء',
  'النمل',
  'القصص',
  'العنكبوت',
  'الروم',
  'لقمان',
  'السجدة',
  'الأحزاب',
  'سبإ',
  'فاطر',
  'يس',
  'الصافات',
  'ص',
  'الزمر',
  'غافر',
  'فصلت',
  'الشورى',
  'الزخرف',
  'الدخان',
  'الجاثية',
  'الأحقاف',
  'محمد',
  'الفتح',
  'الحجرات',
  'ق',
  'الذاريات',
  'الطور',
  'النجم',
  'القمر',
  'الرحمٰن',
  'الواقعة',
  'الحديد',
  'المجادلة',
  'الحشر',
  'الممتحنة',
  'الصف',
  'الجمعة',
  'المنافقون',
  'التغابن',
  'الطلاق',
  'التحريم',
  'الملك',
  'القلم',
  'الحاقة',
  'المعارج',
  'نوح',
  'الجن',
  'المزمل',
  'المدثر',
  'القيامة',
  'الإنسان',
  'المرسلات',
  'النبإ',
  'النازعات',
  'عبس',
  'التكوير',
  'الانفطار',
  'المطففين',
  'الانشقاق',
  'البروج',
  'الطارق',
  'الأعلى',
  'الغاشية',
  'الفجر',
  'البلد',
  'الشمس',
  'الليل',
  'الضحى',
  'الشرح',
  'التين',
  'العلق',
  'القدر',
  'البينة',
  'الزلزلة',
  'العاديات',
  'القارعة',
  'التكاثر',
  'العصر',
  'الهمزة',
  'الفيل',
  'قريش',
  'الماعون',
  'الكوثر',
  'الكافرون',
  'النصر',
  'المسد',
  'الإخلاص',
  'الفلق',
  'الناس',
];

/// The name of sura [number] (1..114), or an empty string when the number is
/// outside the mushaf.
String surahName(int number) =>
    number >= 1 && number <= kSurahNames.length ? kSurahNames[number - 1] : '';

/// `سورة البقرة`, for headings and the player.
String surahLabel(int number) {
  final name = surahName(number);
  return name.isEmpty ? 'سورة $number' : 'سورة $name';
}

/// A byte count in the units a reader recognises. Latin digits, because the
/// number sits next to a download button rather than in the Arabic text.
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes بايت';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(kb < 10 ? 1 : 0)} ك.ب';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} ميجا';
  return '${(mb / 1024).toStringAsFixed(1)} جيجا';
}

/// `3:45`, or `1:03:45` once the file is an hour or longer.
String formatPlayback(Duration position) {
  final total = position.inSeconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
  }
  return '$minutes:$seconds';
}
