/// The ninety-nine names, exactly as the source narrates them.
///
/// GENERATED FROM THE SOURCE, NOT TYPED FROM MEMORY. The names are the
/// enumeration of Jami` at-Tirmidhi 3507, taken from its Arabic text on
/// sunnah.com (URL, retrieval date and the count are in PROVENANCE.md).
/// That text enumerates ninety-eight names after the opening of the hadith
/// («هُوَ اللَّهُ الَّذِي لَا إِلَهَ إِلَّا هُوَ»); the first entry here is
/// «الله», the name the hadith opens with, which is how the count reaches
/// ninety-nine — the same way the source's own English translation counts
/// it.
///
/// There is no meaning under a name. A gloss written by the app would be
/// religious content nobody reviewed, so the screen shows the name, its
/// number and the source, and says the explanation is waiting for a
/// verified reference.
library;

/// One name: its place in the list and the name itself. Nothing else: the
/// app does not explain a name of Allah on its own authority.
final class AsmaName {
  const AsmaName({required this.index, required this.nameAr});

  /// 1..99, in the order the source narrates.
  final int index;

  final String nameAr;
}

/// Where the names come from: shown on the screen, and the reason the list
/// above is trustworthy.
const String kAsmaSourceAr =
    'الأسماء من رواية جامع الترمذي (حديث ٣٥٠٧) عن أبي هريرة رضي الله عنه، '
    'بنصّها العربي من sunnah.com.';

/// What the source says about the narration itself: it is not a sound
/// hadith by the grading the source prints, and the screen says so rather
/// than presenting the list as an agreed text.
const String kAsmaGradeAr =
    'الرواية عند الترمذي من طريق صفوان بن صالح، وحكم الدار السلام على الحديث '
    'بالضعف، وذكر الأسماء فيه من هذه الرواية.';

/// Why a name has no explanation under it, said plainly.
const String kAsmaMeaningPendingAr =
    'المعنى والشرح محتاجين مرجع متحقَّق — هنضيفهم بعد المراجعة.';

/// The ninety-nine, in the source's order.
const List<AsmaName> kAsmaNames = <AsmaName>[
  AsmaName(index: 1, nameAr: 'اللَّهُ'),
  AsmaName(index: 2, nameAr: 'الرَّحْمَنُ'),
  AsmaName(index: 3, nameAr: 'الرَّحِيمُ'),
  AsmaName(index: 4, nameAr: 'الْمَلِكُ'),
  AsmaName(index: 5, nameAr: 'الْقُدُّوسُ'),
  AsmaName(index: 6, nameAr: 'السَّلاَمُ'),
  AsmaName(index: 7, nameAr: 'الْمُؤْمِنُ'),
  AsmaName(index: 8, nameAr: 'الْمُهَيْمِنُ'),
  AsmaName(index: 9, nameAr: 'الْعَزِيزُ'),
  AsmaName(index: 10, nameAr: 'الْجَبَّارُ'),
  AsmaName(index: 11, nameAr: 'الْمُتَكَبِّرُ'),
  AsmaName(index: 12, nameAr: 'الْخَالِقُ'),
  AsmaName(index: 13, nameAr: 'الْبَارِئُ'),
  AsmaName(index: 14, nameAr: 'الْمُصَوِّرُ'),
  AsmaName(index: 15, nameAr: 'الْغَفَّارُ'),
  AsmaName(index: 16, nameAr: 'الْقَهَّارُ'),
  AsmaName(index: 17, nameAr: 'الْوَهَّابُ'),
  AsmaName(index: 18, nameAr: 'الرَّزَّاقُ'),
  AsmaName(index: 19, nameAr: 'الْفَتَّاحُ'),
  AsmaName(index: 20, nameAr: 'الْعَلِيمُ'),
  AsmaName(index: 21, nameAr: 'الْقَابِضُ'),
  AsmaName(index: 22, nameAr: 'الْبَاسِطُ'),
  AsmaName(index: 23, nameAr: 'الْخَافِضُ'),
  AsmaName(index: 24, nameAr: 'الرَّافِعُ'),
  AsmaName(index: 25, nameAr: 'الْمُعِزُّ'),
  AsmaName(index: 26, nameAr: 'الْمُذِلُّ'),
  AsmaName(index: 27, nameAr: 'السَّمِيعُ'),
  AsmaName(index: 28, nameAr: 'الْبَصِيرُ'),
  AsmaName(index: 29, nameAr: 'الْحَكَمُ'),
  AsmaName(index: 30, nameAr: 'الْعَدْلُ'),
  AsmaName(index: 31, nameAr: 'اللَّطِيفُ'),
  AsmaName(index: 32, nameAr: 'الْخَبِيرُ'),
  AsmaName(index: 33, nameAr: 'الْحَلِيمُ'),
  AsmaName(index: 34, nameAr: 'الْعَظِيمُ'),
  AsmaName(index: 35, nameAr: 'الْغَفُورُ'),
  AsmaName(index: 36, nameAr: 'الشَّكُورُ'),
  AsmaName(index: 37, nameAr: 'الْعَلِيُّ'),
  AsmaName(index: 38, nameAr: 'الْكَبِيرُ'),
  AsmaName(index: 39, nameAr: 'الْحَفِيظُ'),
  AsmaName(index: 40, nameAr: 'الْمُقِيتُ'),
  AsmaName(index: 41, nameAr: 'الْحَسِيبُ'),
  AsmaName(index: 42, nameAr: 'الْجَلِيلُ'),
  AsmaName(index: 43, nameAr: 'الْكَرِيمُ'),
  AsmaName(index: 44, nameAr: 'الرَّقِيبُ'),
  AsmaName(index: 45, nameAr: 'الْمُجِيبُ'),
  AsmaName(index: 46, nameAr: 'الْوَاسِعُ'),
  AsmaName(index: 47, nameAr: 'الْحَكِيمُ'),
  AsmaName(index: 48, nameAr: 'الْوَدُودُ'),
  AsmaName(index: 49, nameAr: 'الْمَجِيدُ'),
  AsmaName(index: 50, nameAr: 'الْبَاعِثُ'),
  AsmaName(index: 51, nameAr: 'الشَّهِيدُ'),
  AsmaName(index: 52, nameAr: 'الْحَقُّ'),
  AsmaName(index: 53, nameAr: 'الْوَكِيلُ'),
  AsmaName(index: 54, nameAr: 'الْقَوِيُّ'),
  AsmaName(index: 55, nameAr: 'الْمَتِينُ'),
  AsmaName(index: 56, nameAr: 'الْوَلِيُّ'),
  AsmaName(index: 57, nameAr: 'الْحَمِيدُ'),
  AsmaName(index: 58, nameAr: 'الْمُحْصِي'),
  AsmaName(index: 59, nameAr: 'الْمُبْدِئُ'),
  AsmaName(index: 60, nameAr: 'الْمُعِيدُ'),
  AsmaName(index: 61, nameAr: 'الْمُحْيِي'),
  AsmaName(index: 62, nameAr: 'الْمُمِيتُ'),
  AsmaName(index: 63, nameAr: 'الْحَىُّ'),
  AsmaName(index: 64, nameAr: 'الْقَيُّومُ'),
  AsmaName(index: 65, nameAr: 'الْوَاجِدُ'),
  AsmaName(index: 66, nameAr: 'الْمَاجِدُ'),
  AsmaName(index: 67, nameAr: 'الْوَاحِدُ'),
  AsmaName(index: 68, nameAr: 'الصَّمَدُ'),
  AsmaName(index: 69, nameAr: 'الْقَادِرُ'),
  AsmaName(index: 70, nameAr: 'الْمُقْتَدِرُ'),
  AsmaName(index: 71, nameAr: 'الْمُقَدِّمُ'),
  AsmaName(index: 72, nameAr: 'الْمُؤَخِّرُ'),
  AsmaName(index: 73, nameAr: 'الأَوَّلُ'),
  AsmaName(index: 74, nameAr: 'الآخِرُ'),
  AsmaName(index: 75, nameAr: 'الظَّاهِرُ'),
  AsmaName(index: 76, nameAr: 'الْبَاطِنُ'),
  AsmaName(index: 77, nameAr: 'الْوَالِي'),
  AsmaName(index: 78, nameAr: 'الْمُتَعَالِي'),
  AsmaName(index: 79, nameAr: 'الْبَرُّ'),
  AsmaName(index: 80, nameAr: 'التَّوَّابُ'),
  AsmaName(index: 81, nameAr: 'الْمُنْتَقِمُ'),
  AsmaName(index: 82, nameAr: 'الْعَفُوُّ'),
  AsmaName(index: 83, nameAr: 'الرَّءُوفُ'),
  AsmaName(index: 84, nameAr: 'مَالِكُ الْمُلْكِ'),
  AsmaName(index: 85, nameAr: 'ذُو الْجَلاَلِ وَالإِكْرَامِ'),
  AsmaName(index: 86, nameAr: 'الْمُقْسِطُ'),
  AsmaName(index: 87, nameAr: 'الْجَامِعُ'),
  AsmaName(index: 88, nameAr: 'الْغَنِيُّ'),
  AsmaName(index: 89, nameAr: 'الْمُغْنِي'),
  AsmaName(index: 90, nameAr: 'الْمَانِعُ'),
  AsmaName(index: 91, nameAr: 'الضَّارُّ'),
  AsmaName(index: 92, nameAr: 'النَّافِعُ'),
  AsmaName(index: 93, nameAr: 'النُّورُ'),
  AsmaName(index: 94, nameAr: 'الْهَادِي'),
  AsmaName(index: 95, nameAr: 'الْبَدِيعُ'),
  AsmaName(index: 96, nameAr: 'الْبَاقِي'),
  AsmaName(index: 97, nameAr: 'الْوَارِثُ'),
  AsmaName(index: 98, nameAr: 'الرَّشِيدُ'),
  AsmaName(index: 99, nameAr: 'الصَّبُورُ'),
];
