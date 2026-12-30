import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_mobile/src/hadith_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('opening a source link', () {
    test('refuses anything that is not https', () async {
      expect(await openHadithSource('http://sunnah.com/bukhari:1'), isFalse);
      expect(await openHadithSource('javascript:alert(1)'), isFalse);
      expect(await openHadithSource(''), isFalse);
      expect(await openHadithSource('not a url'), isFalse);
    });

    test('a link nothing can open reports false instead of throwing', () async {
      // No launcher plugin is registered in the test binding: this is the
      // "device has no app for it" case, and it must come back as a value.
      expect(await openHadithSource('https://sunnah.com/bukhari:1'), isFalse);
    });
  });

  group('sharing', () {
    test('empty text is not handed to the share sheet', () async {
      expect(await shareHadithText(''), isFalse);
      expect(await shareHadithText('   '), isFalse);
    });
  });
}
