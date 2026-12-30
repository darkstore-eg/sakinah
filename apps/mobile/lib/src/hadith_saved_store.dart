import 'package:sakina_hadith/sakina_hadith.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's saved hadith ids, kept on the device.
///
/// Only the ids are stored. The hadith text itself is never copied out of
/// the dataset: saving a hadith marks it, it does not duplicate it.
final class SharedPreferencesHadithSavedStore implements HadithSavedStore {
  const SharedPreferencesHadithSavedStore();

  static const _key = 'hadith.saved.ids';

  @override
  Future<Set<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return {...?prefs.getStringList(_key)};
  }

  @override
  Future<void> save(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, ids.toList()..sort());
  }
}
