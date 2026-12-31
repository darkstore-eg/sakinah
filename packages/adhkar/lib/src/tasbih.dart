/// The misbaha: one big counter for the four dhikr a person says after a
/// prayer, kept between sessions.
///
/// Pure Dart: the storage is the same [KeyValueStore] the adhkar counter
/// uses, so the tests run without a platform plugin and the screen never
/// touches a file itself.
library;

import 'dart:convert';

import 'progress.dart' show KeyValueStore;

/// The dhikr the counter offers.
///
/// Exactly the four the app was asked for, in the order they are said after
/// a prayer. The label is the dhikr itself, not a description of it.
enum TasbihDhikr {
  subhanAllah(id: 'subhan_allah', labelAr: 'سبحان الله'),
  alhamdulillah(id: 'alhamdulillah', labelAr: 'الحمد لله'),
  allahuAkbar(id: 'allahu_akbar', labelAr: 'الله أكبر'),
  laIlahaIllaAllah(id: 'la_ilaha_illa_allah', labelAr: 'لا إله إلا الله');

  const TasbihDhikr({required this.id, required this.labelAr});

  /// Stable id, what the stored record holds. Renaming a label must never
  /// lose a count.
  final String id;

  final String labelAr;

  static TasbihDhikr fromId(Object? raw) => values.firstWhere(
        (dhikr) => dhikr.id == raw,
        orElse: () => TasbihDhikr.subhanAllah,
      );
}

/// The targets the screen offers: 33, 100, or none at all.
///
/// Kept as a list of values the UI renders, so the screen has no numbers of
/// its own and a new target is a one-line change here.
const tasbihTargets = <int>[33, 100];

/// The counter's whole state: which dhikr is showing, how many times each
/// one was said, and the target for the one showing.
///
/// A count belongs to its dhikr: switching from «سبحان الله» to «الحمد لله»
/// must not carry 33 taps over to the other one. The target is shared,
/// because it is a habit of the person, not of a phrase.
final class TasbihState {
  const TasbihState({
    this.dhikr = TasbihDhikr.subhanAllah,
    this.counts = const <TasbihDhikr, int>{},
    this.target = 33,
  });

  final TasbihDhikr dhikr;
  final Map<TasbihDhikr, int> counts;

  /// How many times the current dhikr is aimed at, or null for no target.
  final int? target;

  /// Taps on the dhikr showing now.
  int get count => counts[dhikr] ?? 0;

  /// True once the target is reached. Counting goes on past it: a person
  /// who says 34 is not doing anything wrong, and a counter that refuses a
  /// tap is worse than one that keeps counting.
  bool get reachedTarget => target != null && count >= target!;

  TasbihState withTap() => TasbihState(
      dhikr: dhikr, counts: {...counts, dhikr: count + 1}, target: target);

  /// Clears the dhikr showing now, and leaves the others alone.
  TasbihState withReset() =>
      TasbihState(dhikr: dhikr, counts: {...counts, dhikr: 0}, target: target);

  TasbihState withDhikr(TasbihDhikr next) =>
      TasbihState(dhikr: next, counts: counts, target: target);

  /// Null means no target.
  TasbihState withTarget(int? next) =>
      TasbihState(dhikr: dhikr, counts: counts, target: next);

  Map<String, Object?> toJson() => {
        'dhikr': dhikr.id,
        'target': target,
        'counts': {
          for (final entry in counts.entries) entry.key.id: entry.value,
        },
      };

  /// Reads a stored record. Anything unreadable falls back to a fresh
  /// state rather than throwing: a counter that will not open is worse than
  /// one that starts at zero.
  factory TasbihState.fromJson(Map<String, Object?> json) {
    final rawCounts = json['counts'];
    final counts = <TasbihDhikr, int>{};
    if (rawCounts is Map) {
      for (final dhikr in TasbihDhikr.values) {
        final value = rawCounts[dhikr.id];
        if (value is int && value >= 0) counts[dhikr] = value;
      }
    }
    final rawTarget = json['target'];
    return TasbihState(
      dhikr: TasbihDhikr.fromId(json['dhikr']),
      counts: counts,
      // A target of zero or a negative number is not a target: no target.
      target: rawTarget is int && rawTarget > 0 ? rawTarget : null,
    );
  }
}

/// Reads and writes the counter, so it survives closing the app.
final class TasbihStore {
  TasbihStore({required this.store, this.key = 'sakina.tasbih.v1'});

  final KeyValueStore store;
  final String key;

  Future<TasbihState> load() async {
    final raw = await store.read(key);
    if (raw == null || raw.isEmpty) return const TasbihState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const TasbihState();
      return TasbihState.fromJson(decoded.cast<String, Object?>());
    } on FormatException {
      return const TasbihState();
    }
  }

  Future<TasbihState> save(TasbihState state) async {
    await store.write(key, jsonEncode(state.toJson()));
    return state;
  }

  Future<TasbihState> tap() async => save((await load()).withTap());

  Future<TasbihState> reset() async => save((await load()).withReset());

  Future<TasbihState> select(TasbihDhikr dhikr) async =>
      save((await load()).withDhikr(dhikr));

  Future<TasbihState> setTarget(int? target) async =>
      save((await load()).withTarget(target));
}
