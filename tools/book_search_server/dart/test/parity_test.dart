// Parity test: the Dart port must return exactly what search.py returns for the
// same questions on the same index. scripts/parity.sh builds the index, records
// the Python answers, then runs this file.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:sqlite3/open.dart';

import '../book_search.dart';
import 'package:test/test.dart';

void main() {
  // Some machines have only libsqlite3.so.0 (no -dev package). CI installs the
  // dev package; locally SAKINA_SQLITE_LIB can point at the versioned file.
  final libPath = Platform.environment['SAKINA_SQLITE_LIB'];
  if (libPath != null && libPath.isNotEmpty) {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open(libPath));
  }
  final dbPath = Platform.environment['SAKINA_DB'];
  final expectedPath = Platform.environment['SAKINA_EXPECTED'];

  group('normalisation', () {
    test('strips tashkeel and folds alef, ya, ta marbuta', () {
      expect(normalize('الصَّلَاةُ'), 'الصلاه');
      expect(normalize('إِسْلَام'), 'اسلام');
      expect(normalize('مُصْطَفَى'), 'مصطفي');
    });

    test('maps dialect words the same way the index was built', () {
      expect(queryTerms('زكاة الدهب'), containsAll(<String>['زكاه', 'ذهب']));
      expect(queryTerms('ينفع اصلي وانا قاعد'), contains('يجوز'));
      expect(queryTerms('ازاي اتوضى'), contains('كيف'));
    });

    test('drops stopwords and one-letter tokens', () {
      expect(queryTerms('هل في حكم الصلاة'), isNot(contains('هل')));
      expect(queryTerms('هل في حكم الصلاة'), contains('الصلاه'));
    });
  });

  test('Dart results match search.py on the fixture index', () {
    expect(dbPath, isNotNull, reason: 'SAKINA_DB is not set');
    expect(expectedPath, isNotNull, reason: 'SAKINA_EXPECTED is not set');
    final expected = jsonDecode(File(expectedPath!).readAsStringSync()) as Map<String, dynamic>;
    final engine = BookSearch(dbPath!);
    addTearDown(engine.close);

    for (final entry in expected.entries) {
      final want = (entry.value as List).cast<Map<String, dynamic>>();
      final got = (engine.search(entry.key, limit: 5)['results'] as List).cast<Map<String, dynamic>>();
      expect(got.length, want.length, reason: 'different number of results for "${entry.key}"');
      for (var i = 0; i < want.length; i++) {
        expect(got[i]['book'], want[i]['book'], reason: '"${entry.key}" result $i book');
        expect(got[i]['page'], want[i]['page'], reason: '"${entry.key}" result $i page');
        expect(got[i]['category'], want[i]['category'], reason: '"${entry.key}" result $i category');
      }
    }
  });
}
