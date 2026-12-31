import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Where the app was when it was last closed.
///
/// Two things only: the section that was open, and the mushaf page the
/// reader stopped on. It is what makes the app open where the person left
/// it instead of at the top of the home screen every time.
class LastPosition {
  const LastPosition({this.tab = homeTab, this.quranPage, this.quranSurah});

  /// The section id, matching [SakinaTab] names. The id, not an index: a
  /// section can leave the bar (the books service cleared, the hadith
  /// dataset missing) and an index would then point at its neighbour.
  final String tab;

  /// The mushaf page the reader was on, or null when the reader was never
  /// opened.
  final int? quranPage;

  /// The sura the reader was playing, when it was opened from the index. A
  /// page can hold the start of more than one sura, so the page alone cannot
  /// say which one to resume.
  final int? quranSurah;

  static const String homeTab = 'home';

  LastPosition copyWith({String? tab, int? quranPage, int? quranSurah}) =>
      LastPosition(
        tab: tab ?? this.tab,
        quranPage: quranPage ?? this.quranPage,
        quranSurah: quranSurah ?? this.quranSurah,
      );

  Map<String, Object?> toJson() => <String, Object?>{
    'tab': tab,
    if (quranPage != null) 'page': quranPage,
    if (quranSurah != null) 'surah': quranSurah,
  };

  /// Reads a stored record. A record that is not the shape written here is
  /// null, never a half-filled position.
  static LastPosition? fromJson(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, dynamic>) return null;
    final tab = decoded['tab'];
    final page = decoded['page'];
    final surah = decoded['surah'];
    if (tab is! String || tab.isEmpty) return null;
    return LastPosition(
      tab: tab,
      quranPage: page is int && page > 0 ? page : null,
      quranSurah: surah is int && surah > 0 ? surah : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LastPosition &&
      other.tab == tab &&
      other.quranPage == quranPage &&
      other.quranSurah == quranSurah;

  @override
  int get hashCode => Object.hash(tab, quranPage, quranSurah);

  @override
  String toString() =>
      'LastPosition($tab, page: $quranPage, sura: $quranSurah)';
}

/// Where the position lives between launches.
abstract interface class LastPositionStore {
  Future<LastPosition?> load();

  Future<void> save(LastPosition position);
}

/// Keeps the position in the app's own preferences: one small JSON record,
/// no network and no account.
final class SharedPreferencesLastPositionStore implements LastPositionStore {
  const SharedPreferencesLastPositionStore();

  static const String _key = 'app.last.position';

  @override
  Future<LastPosition?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    return raw == null ? null : LastPosition.fromJson(raw);
  }

  @override
  Future<void> save(LastPosition position) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(position.toJson()));
  }
}
