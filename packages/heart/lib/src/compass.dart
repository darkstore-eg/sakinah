/// بوصلة الخير: one good deed suggested for today, and the record of the
/// ones done.
///
/// The suggestion comes from a fixed list of eighteen that ships inside the
/// app, so it works with no network at all. Which deed a day gets is decided by the
/// date itself, never by chance: the same date gives the same deed on
/// every device, on every open, and it moves on when the date does.
library;

import 'dart:convert';

import 'day.dart';
import 'store.dart';

/// One deed on the list: what it is, and one ordinary way to do it.
///
/// The note is an example, not a ruling. Nothing here ranks the deeds or
/// prefers one over another, and the list is only an order to walk
/// through.
final class GoodDeed {
  const GoodDeed({
    required this.id,
    required this.titleAr,
    required this.noteAr,
  });

  final String id;
  final String titleAr;
  final String noteAr;
}

const kGoodDeeds = <GoodDeed>[
  GoodDeed(
    id: 'sadaqah',
    titleAr: 'صدقة',
    noteAr: 'مبلغ صغير، أو حاجة تنفع حد.',
  ),
  GoodDeed(
    id: 'parents',
    titleAr: 'بر الوالدين',
    noteAr: 'مكالمة، زيارة، أو دعوة من القلب.',
  ),
  GoodDeed(
    id: 'family_ties',
    titleAr: 'صلة رحم',
    noteAr: 'اتصل بقريب ما سألتش عنه من فترة.',
  ),
  GoodDeed(
    id: 'help',
    titleAr: 'مساعدة حد',
    noteAr: 'حاجة صغيرة تعملها لحد النهاردة.',
  ),
  GoodDeed(id: 'dhikr', titleAr: 'ذكر', noteAr: 'دقيقة ذكر بالقلب أو باللسان.'),
  GoodDeed(
    id: 'no_money',
    titleAr: 'عمل مش محتاج فلوس',
    noteAr: 'تشيل حاجة من الطريق، أو تبتسم في وش حد.',
  ),
  GoodDeed(
    id: 'iftar_fasting',
    titleAr: 'إفطار صائم',
    noteAr: 'لو تقدر، إفطار لحد صايم النهاردة.',
  ),
  GoodDeed(
    id: 'visit_sick',
    titleAr: 'زيارة مريض',
    noteAr: 'زيارة قصيرة، أو سؤال واطمنان.',
  ),
  GoodDeed(
    id: 'remove_harm',
    titleAr: 'إماطة الأذى عن الطريق',
    noteAr: 'تشيل حاجة بتأذي الناس من الطريق.',
  ),
  GoodDeed(
    id: 'kind_word',
    titleAr: 'الكلمة الطيبة',
    noteAr: 'كلمة حلوة لحد محتاجها.',
  ),
  GoodDeed(
    id: 'istighfar',
    titleAr: 'استغفار',
    noteAr: 'دقيقة استغفار بالقلب أو باللسان.',
  ),
  GoodDeed(
    id: 'dua_for_someone',
    titleAr: 'دعاء لحد بتحبه',
    noteAr: 'ادعي لحد بتحبه بالخير.',
  ),
  GoodDeed(
    id: 'teach_something',
    titleAr: 'تعليم حد حاجة نافعة',
    noteAr: 'علّم حد حاجة بسيطة تعرفها.',
  ),
  GoodDeed(
    id: 'reconcile',
    titleAr: 'إصلاح بين الناس',
    noteAr: 'كلمة تقرّب بين اتنين متخاصمين.',
  ),
  GoodDeed(
    id: 'honor_guest',
    titleAr: 'إكرام الضيف',
    noteAr: 'استقبال طيب وقهوة لحد بيزورك.',
  ),
  GoodDeed(
    id: 'forgive',
    titleAr: 'العفو عمّن قدر عليه',
    noteAr: 'تسامح حد زعّلك وانت قادر ترد.',
  ),
  GoodDeed(
    id: 'meet_need',
    titleAr: 'قضاء حاجة حد',
    noteAr: 'خلّص مشوار أو حاجة حد محتاجها.',
  ),
  GoodDeed(
    id: 'neighbor',
    titleAr: 'صلة الجار',
    noteAr: 'اطمن على جارك أو ابعتله حاجة.',
  ),
];

GoodDeed? goodDeedById(String id) {
  for (final deed in kGoodDeeds) {
    if (deed.id == id) return deed;
  }
  return null;
}

/// The deed the date itself picks: the day's own number, modulo the list
/// length.
///
/// No random source is involved, so opening the section twice in a minute
/// shows the same deed, and a build on another phone shows the same deed
/// on the same date. It changes exactly once per day.
GoodDeed deedForDay(DateTime day) =>
    kGoodDeeds[dayNumber(day) % kGoodDeeds.length];

/// A day on which a deed was marked done.
final class DoneDeed {
  const DoneDeed({required this.day, required this.deedId});

  /// Local calendar day, `yyyy-mm-dd`.
  final String day;
  final String deedId;

  /// The deed this day recorded. Null when the id is not in this build's
  /// list, so an older record still reads as "a deed was done".
  GoodDeed? get deed => goodDeedById(deedId);
}

/// Reads and writes which deed was done on which day.
final class CompassStore {
  CompassStore({
    required this.store,
    required this.clock,
    this.key = 'sakina.heart.compass.v1',
    this.keepDays = 60,
  });

  final KeyValueStore store;
  final DateTime Function() clock;
  final String key;

  /// How many days the log keeps, newest first.
  final int keepDays;

  /// Today as the record keys it.
  String get today => dayKey(clock());

  /// Today's suggestion, from the date alone.
  GoodDeed get todayDeed => deedForDay(clock());

  Future<bool> isDoneToday() async => (await _loadDone()).containsKey(today);

  /// Records today's deed. Marking twice is not an error: the day keeps
  /// one deed either way.
  Future<void> markDone(GoodDeed deed) async {
    final done = await _loadDone();
    done[today] = deed.id;
    await _save(done);
  }

  /// Takes today's mark back, for a tap that was a mistake.
  Future<void> undoToday() async {
    final done = await _loadDone();
    if (done.remove(today) == null) return;
    await _save(done);
  }

  /// The days before today, newest first: what the log shows.
  Future<List<DoneDeed>> history({int limit = 14}) async {
    final done = await _loadDone();
    final days = done.keys.where((day) => day != today).toList()
      ..sort((a, b) => b.compareTo(a));
    return <DoneDeed>[
      for (final day in days.take(limit))
        DoneDeed(day: day, deedId: done[day]!),
    ];
  }

  Future<Map<String, String>> _loadDone() async {
    final raw = await store.read(key);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, String>{};
      final done = decoded['done'];
      if (done is! Map) return <String, String>{};
      final entries = <String, String>{};
      for (final entry in done.entries) {
        final day = entry.key;
        final deedId = entry.value;
        if (day is! String || deedId is! String) continue;
        if (parseDayKey(day) == null || deedId.isEmpty) continue;
        entries[day] = deedId;
      }
      return entries;
    } on FormatException {
      // A corrupted record must not stop the section from opening.
      return <String, String>{};
    }
  }

  Future<void> _save(Map<String, String> done) async {
    final kept = done.keys.toList()..sort((a, b) => b.compareTo(a));
    await store.write(
      key,
      jsonEncode(<String, Object?>{
        'v': 1,
        'done': <String, Object?>{
          for (final day in kept.take(keepDays)) day: done[day],
        },
      }),
    );
  }
}
