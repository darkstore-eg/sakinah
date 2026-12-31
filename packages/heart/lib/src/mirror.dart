/// مرآة القلب: the day's answers, kept on the device.
///
/// Three yes/no questions and one intention for tomorrow. Every answer is
/// optional: an unanswered question is null and is not written at all, so
/// a day the person did not open holds nothing. There is no score, no
/// streak and no comparison stored here — only what was answered.
library;

import 'dart:convert';

import 'day.dart';
import 'store.dart';

/// One question of the daily mirror.
enum MirrorQuestion {
  prayer('prayer', 'صليت النهاردة؟', 'صلاة'),
  quran('quran', 'قرأت من القرآن؟', 'قرآن'),
  dhikr('dhikr', 'ذكرت الله؟', 'ذكر');

  const MirrorQuestion(this.id, this.questionAr, this.shortAr);

  final String id;

  /// The question as the screen asks it.
  final String questionAr;

  /// One word for the log: the question without the asking.
  final String shortAr;

  static MirrorQuestion? byId(String id) {
    for (final question in values) {
      if (question.id == id) return question;
    }
    return null;
  }
}

/// One act the person may want to improve tomorrow.
///
/// The list is fixed and local. It is a set of choices, not a ranking: the
/// section never says one of them is better than another, and the order
/// here is only an order.
final class ImproveOption {
  const ImproveOption(this.id, this.labelAr);

  final String id;
  final String labelAr;
}

const kImproveOptions = <ImproveOption>[
  ImproveOption('prayer_ontime', 'الصلاة في وقتها'),
  ImproveOption('quran_daily', 'ورد قرآن يومي'),
  ImproveOption('dhikr_after_prayer', 'الذكر بعد الصلاة'),
  ImproveOption('parents', 'بر الوالدين'),
  ImproveOption('family_ties', 'صلة الرحم'),
  ImproveOption('sadaqah', 'صدقة'),
];

ImproveOption? improveOptionById(String id) {
  for (final option in kImproveOptions) {
    if (option.id == id) return option;
  }
  return null;
}

/// One day of answers. Everything is nullable: null means the question was
/// left alone, which is a valid way to use the screen.
final class MirrorEntry {
  const MirrorEntry({
    required this.day,
    this.prayed,
    this.quran,
    this.dhikr,
    this.improve,
  });

  /// Local calendar day, `yyyy-mm-dd`.
  final String day;
  final bool? prayed;
  final bool? quran;
  final bool? dhikr;

  /// The id of the chosen [ImproveOption], or null.
  final String? improve;

  bool? answerFor(MirrorQuestion question) => switch (question) {
        MirrorQuestion.prayer => prayed,
        MirrorQuestion.quran => quran,
        MirrorQuestion.dhikr => dhikr,
      };

  /// True when the day holds no answer at all: such a day is not stored.
  bool get isEmpty =>
      prayed == null && quran == null && dhikr == null && improve == null;

  /// This entry with one answer set, or cleared when [value] is null.
  MirrorEntry withAnswer(MirrorQuestion question, bool? value) =>
      switch (question) {
        MirrorQuestion.prayer => MirrorEntry(
            day: day,
            prayed: value,
            quran: quran,
            dhikr: dhikr,
            improve: improve,
          ),
        MirrorQuestion.quran => MirrorEntry(
            day: day,
            prayed: prayed,
            quran: value,
            dhikr: dhikr,
            improve: improve,
          ),
        MirrorQuestion.dhikr => MirrorEntry(
            day: day,
            prayed: prayed,
            quran: quran,
            dhikr: value,
            improve: improve,
          ),
      };

  MirrorEntry withImprove(String? id) => MirrorEntry(
        day: day,
        prayed: prayed,
        quran: quran,
        dhikr: dhikr,
        improve: id,
      );

  /// Only the answered questions are written: an untouched question leaves
  /// no key, so the record says what the person said and nothing more.
  Map<String, Object?> toJson() => <String, Object?>{
        'day': day,
        if (prayed != null) 'prayed': prayed,
        if (quran != null) 'quran': quran,
        if (dhikr != null) 'dhikr': dhikr,
        if (improve != null) 'improve': improve,
      };

  factory MirrorEntry.fromJson(Map<String, Object?> json) {
    final day = json['day'];
    if (day is! String || parseDayKey(day) == null) {
      throw const FormatException('mirror entry without a day');
    }
    final improve = json['improve'];
    return MirrorEntry(
      day: day,
      prayed: json['prayed'] is bool ? json['prayed'] as bool : null,
      quran: json['quran'] is bool ? json['quran'] as bool : null,
      dhikr: json['dhikr'] is bool ? json['dhikr'] as bool : null,
      // An id this build does not know is dropped rather than shown as a
      // blank choice: the list may change between releases.
      improve: improve is String && improveOptionById(improve) != null
          ? improve
          : null,
    );
  }
}

/// Reads and writes the mirror's days.
///
/// One record holds every stored day. A day with no answers is never
/// written, and old days are pruned to [keepDays] so the record stays a
/// short log rather than growing forever.
final class MirrorStore {
  MirrorStore({
    required this.store,
    required this.clock,
    this.key = 'sakina.heart.mirror.v1',
    this.keepDays = 60,
  });

  final KeyValueStore store;
  final DateTime Function() clock;
  final String key;

  /// How many days the log keeps, newest first.
  final int keepDays;

  /// Today as the record keys it.
  String get today => dayKey(clock());

  /// Today's entry, or an empty one when nothing was answered yet.
  Future<MirrorEntry> loadToday() async =>
      (await _loadDays())[today] ?? MirrorEntry(day: today);

  /// Sets one answer for today. A null [value] clears it, which is how a
  /// tap on the chosen answer undoes it.
  Future<MirrorEntry> answer(MirrorQuestion question, bool? value) async {
    final days = await _loadDays();
    final next = (days[today] ?? MirrorEntry(day: today)).withAnswer(
      question,
      value,
    );
    days[today] = next;
    await _save(days);
    return next;
  }

  /// Sets or clears tomorrow's intention for today's record.
  Future<MirrorEntry> setImprove(String? id) async {
    final days = await _loadDays();
    final next = (days[today] ?? MirrorEntry(day: today)).withImprove(id);
    days[today] = next;
    await _save(days);
    return next;
  }

  /// Every stored day, newest first, today included.
  Future<List<MirrorEntry>> loadAll() async {
    final days = await _loadDays();
    final entries = days.values.where((entry) => !entry.isEmpty).toList()
      ..sort((a, b) => b.day.compareTo(a.day));
    return entries;
  }

  /// The days before today, newest first: what the log shows.
  Future<List<MirrorEntry>> history({int limit = 14}) async {
    final all = await loadAll();
    return all.where((entry) => entry.day != today).take(limit).toList();
  }

  Future<Map<String, MirrorEntry>> _loadDays() async {
    final raw = await store.read(key);
    if (raw == null || raw.isEmpty) return <String, MirrorEntry>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, MirrorEntry>{};
      final days = decoded['days'];
      if (days is! Map) return <String, MirrorEntry>{};
      final entries = <String, MirrorEntry>{};
      for (final entry in days.entries) {
        final day = entry.key;
        final value = entry.value;
        if (day is! String || value is! Map) continue;
        try {
          entries[day] = MirrorEntry.fromJson(
            value.cast<String, Object?>(),
          );
        } on FormatException {
          // One unreadable day must not cost the others.
          continue;
        }
      }
      return entries;
    } on FormatException {
      // A corrupted record must not stop the section from opening.
      return <String, MirrorEntry>{};
    }
  }

  Future<void> _save(Map<String, MirrorEntry> days) async {
    final kept = days.entries.where((entry) => !entry.value.isEmpty).toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    final trimmed = kept.take(keepDays);
    await store.write(
      key,
      jsonEncode(<String, Object?>{
        'v': 1,
        'days': <String, Object?>{
          for (final entry in trimmed) entry.key: entry.value.toJson(),
        },
      }),
    );
  }
}
