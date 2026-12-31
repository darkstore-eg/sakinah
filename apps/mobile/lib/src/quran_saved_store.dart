import 'package:sakina_quran/quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The ayat the reader saved, kept on the device.
///
/// Only the references (`2:255`) are stored, newest first. The text itself
/// is never copied out of the shipped dataset, so saving an ayah marks it
/// rather than duplicating it.
final class SharedPreferencesSavedAyahStore implements SavedAyahStore {
  const SharedPreferencesSavedAyahStore();

  static const String _key = 'quran.saved.refs';

  @override
  Future<List<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return <String>[...?prefs.getStringList(_key)];
  }

  @override
  Future<void> save(List<String> refs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, refs);
  }
}
