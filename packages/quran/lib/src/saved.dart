/// The ayat the reader saved («المحفوظة»), and the store behind them.
///
/// Only the reference (`2:255`) is kept, newest first. The text is never
/// copied out of the approved dataset: a corrected text ships with the next
/// build and every saved ayah shows the correction, and the list cannot
/// drift into a second copy of the mushaf.
library;

import 'package:flutter/foundation.dart';

import 'model.dart';

/// Where the saved ayah references live. The app decides the storage, so the
/// section is testable without a device.
abstract interface class SavedAyahStore {
  Future<List<String>> load();

  Future<void> save(List<String> refs);
}

/// In-memory store: every test that is not about persistence, and a build
/// with nowhere to write.
final class MemorySavedAyahStore implements SavedAyahStore {
  MemorySavedAyahStore([List<String>? initial]) : _refs = <String>[...?initial];

  List<String> _refs;

  @override
  Future<List<String>> load() async => <String>[..._refs];

  @override
  Future<void> save(List<String> refs) async => _refs = <String>[...refs];
}

/// `2:255` — the reference stored for [ayah].
String ayahRef(Ayah ayah) => '${ayah.sura}:${ayah.number}';

/// The sura and ayah a stored reference names, or null when the string is
/// not one.
({int sura, int number})? parseAyahRef(String raw) {
  final parts = raw.split(':');
  if (parts.length != 2) return null;
  final sura = int.tryParse(parts[0]);
  final number = int.tryParse(parts[1]);
  if (sura == null || number == null || sura < 1 || number < 1) return null;
  return (sura: sura, number: number);
}

/// The saved ayat, resolved against the shipped text.
///
/// One object for the whole section: the reader saves an ayah, the list shows
/// it, and both read the same state without a second trip to the store.
final class SavedAyat extends ChangeNotifier {
  SavedAyat({required SavedAyahStore store, required QuranText text})
    : _store = store,
      _text = text;

  final SavedAyahStore _store;
  final QuranText _text;

  List<String> _refs = const <String>[];
  bool _loaded = false;

  /// True once [load] has run, whatever it found.
  bool get loaded => _loaded;

  int get count => _refs.length;

  List<String> get refs => List<String>.unmodifiable(_refs);

  /// The saved ayat, newest first. A reference the shipped text cannot
  /// resolve is dropped rather than shown as a blank row.
  List<Ayah> get ayat => <Ayah>[
    for (final ref in _refs)
      if (_resolve(ref) case final ayah?) ayah,
  ];

  bool contains(Ayah ayah) => _refs.contains(ayahRef(ayah));

  Ayah? _resolve(String ref) {
    final parsed = parseAyahRef(ref);
    if (parsed == null) return null;
    return _text.ayahAt(parsed.sura, parsed.number);
  }

  /// Reads the stored list once. A failing store leaves the list empty
  /// instead of throwing into the widget tree.
  Future<void> load() async {
    try {
      _refs = <String>[...await _store.load()];
    } on Object {
      _refs = const <String>[];
    }
    _loaded = true;
    notifyListeners();
  }

  /// Saves [ayah], or removes it when it was already saved.
  ///
  /// Returns true when the ayah is now saved, false when it is now removed,
  /// and null when the write failed — in which case the list is left exactly
  /// as it was and the caller says so.
  Future<bool?> toggle(Ayah ayah) async {
    final ref = ayahRef(ayah);
    final next = <String>[..._refs];
    final added = !next.remove(ref);
    if (added) next.insert(0, ref);
    try {
      await _store.save(next);
    } on Object {
      return null;
    }
    _refs = next;
    notifyListeners();
    return added;
  }
}
