// Searching the books the app ships with and the books it downloaded, in
// one answer.
//
// Each pack is its own SQLite index with the same schema as the bundled
// core.db, so the honest way to search them together is one query per index
// and one merge, not a copy of every pack into one database. A pack that is
// not installed simply has no index to open, which is why removing a pack
// takes it out of search without touching this file.
//
// The cost is one query per installed pack, each with its own small limit:
// the work is bounded by the number of packs the reader installed, not by
// how many books they hold.

import 'engine.dart';

/// The books index plus any installed book packs, searched as one list.
final class MultiBookSearch {
  MultiBookSearch(Iterable<String> paths)
    : _paths = <String>[...paths],
      _searches = <BookSearch>[
        for (final path in paths) BookSearch(path),
      ];

  final List<String> _paths;
  List<BookSearch> _searches;

  /// The indexes that are open right now.
  List<String> get paths => List<String>.unmodifiable(_paths);

  int get passageCount =>
      _searches.fold<int>(0, (sum, search) => sum + search.passageCount);

  /// Replaces the set of indexes. Called after a pack is installed or
  /// removed; the old handles are closed, so a removed pack's file is not
  /// held open.
  void setPaths(Iterable<String> paths) {
    final next = <String>[...paths];
    if (next.length == _paths.length) {
      var same = true;
      for (var i = 0; i < next.length; i++) {
        if (next[i] != _paths[i]) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    close();
    _paths
      ..clear()
      ..addAll(next);
    _searches = <BookSearch>[for (final path in next) BookSearch(path)];
  }

  /// The same object `GET /search` returns, so the screen needs no changes.
  ///
  /// Every index is asked for [limit] hits; the merge keeps the best
  /// [limit] of all of them by their bm25 score, which is comparable
  /// between indexes because it is computed the same way in each.
  Map<String, dynamic> search(String query, {int limit = 5}) {
    if (_searches.isEmpty) {
      return <String, dynamic>{
        'query': query,
        'results': <Map<String, dynamic>>[],
        'took_ms': 0,
        'notice': kNotice,
        'attribution': kAttribution,
      };
    }
    final started = DateTime.now().microsecondsSinceEpoch;
    final merged = <Map<String, dynamic>>[];
    final seen = <String>{};
    Map<String, dynamic>? first;
    for (final search in _searches) {
      final answer = search.search(query, limit: limit);
      first ??= answer;
      final results = answer['results'];
      if (results is! List) continue;
      for (final item in results) {
        if (item is! Map) continue;
        final hit = item.cast<String, dynamic>();
        // The same passage can sit in two indexes after a pack that repeats
        // a book the app already ships: show it once.
        final key = '${hit['book']}|${hit['page']}|${hit['snippet']}';
        if (!seen.add(key)) continue;
        merged.add(hit);
      }
    }
    merged.sort(
      (a, b) => _score(a).compareTo(_score(b)),
    );
    final kept = merged.length > limit ? merged.sublist(0, limit) : merged;
    final took = (DateTime.now().microsecondsSinceEpoch - started) ~/ 1000;
    return <String, dynamic>{
      'query': query,
      'results': kept,
      'took_ms': took,
      'notice': first?['notice'] ?? kNotice,
      'attribution': first?['attribution'] ?? kAttribution,
    };
  }

  void close() {
    for (final search in _searches) {
      search.close();
    }
    _searches = <BookSearch>[];
  }

  static double _score(Map<String, dynamic> hit) {
    final score = hit['score'];
    return score is num ? score.toDouble() : 0;
  }
}
