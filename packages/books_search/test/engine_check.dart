import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_books_search/sakina_books_search.dart';

void main() {
  test('the shipped index opens and answers a search', () {
    final path = Platform.environment['SAKINA_DB'];
    if (path == null) return;
    final engine = BookSearch(path);
    for (final q in <String>[
      'زكاة الدهب اللي في البيت بتتحسب ازاي',
      'حكم صلاة الجماعة',
      'اذكار الصباح',
    ]) {
      final raw = engine.search(q, limit: 5);
      final hits = (raw['results'] as List?) ?? const [];
      // ignore: avoid_print
      print(
        'Q: $q -> ${hits.length} results; first: ${hits.isEmpty ? "-" : (hits.first as Map)['book']} / ${hits.isEmpty ? "-" : (hits.first as Map)['page']}',
      );
      expect(hits, isNotEmpty, reason: q);
    }
    engine.close();
  });
}
