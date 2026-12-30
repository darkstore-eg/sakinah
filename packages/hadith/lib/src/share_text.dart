import 'hadith.dart';

/// The text handed to the share sheet for one hadith.
///
/// Only what the record carries is written: no grade line when there is no
/// grade, no takhrij line when the source gives none, and never a claim the
/// record does not make. The source link is always last so a shared hadith
/// can always be traced back.
String buildShareText(Hadith hadith) {
  final lines = <String>[hadith.arabicText];
  if (hadith.narrator != null) {
    lines.add('الراوي: ${hadith.narrator}');
  }
  final place = <String>[
    'الكتاب: ${hadith.bookName}',
    if (hadith.chapterName != null) 'الباب: ${hadith.chapterName}',
    if (hadith.hadithNumber != null) 'رقم الحديث: ${hadith.hadithNumber}',
  ];
  lines.add(place.join(' — '));
  for (final ruling in hadith.rulings) {
    lines.add('الحكم: ${ruling.grade} — ${ruling.scholarName}');
  }
  if (hadith.takhrij != null) {
    lines.add('التخريج: ${hadith.takhrij}');
  }
  if (hadith.isTruncated && hadith.truncationNote != null) {
    lines.add('ملاحظة: ${hadith.truncationNote}');
  }
  lines.add('المصدر: ${hadith.sourceName}');
  lines.add(hadith.sourceUrl);
  return lines.join('\n');
}
