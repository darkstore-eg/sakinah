// The real thing, once: read the catalog from the live CDN, download both
// packs over the network with the same downloader the app uses, check the
// size and sha256 the catalog names, unpack, install, and read a tafsir out
// of the installed files.
//
// Not a test: this is the run that says whether the published files and the
// code agree. It prints what it found, including the first bytes of a
// sample ayah, so the answer can be checked against the source.
//
//   dart run tool/verify_live_packs.dart [--work <dir>]

import 'dart:ffi';
import 'dart:io';

// The files, not the barrel: the barrel also exports the screens, and a
// plain `dart run` cannot compile Flutter widgets. These five are plain
// Dart and are exactly the code the app runs.
import 'package:sakina_content_packs/src/pack_catalog.dart';
import 'package:sakina_content_packs/src/pack_downloader.dart';
import 'package:sakina_content_packs/src/pack_http.dart';
import 'package:sakina_content_packs/src/pack_store.dart';
import 'package:sakina_content_packs/src/tafsir.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

Future<void> main(List<String> arguments) async {
  open.overrideFor(OperatingSystem.linux, () {
    for (final name in <String>['libsqlite3.so', 'libsqlite3.so.0']) {
      try {
        return DynamicLibrary.open(name);
      } on ArgumentError {
        continue;
      }
    }
    throw StateError('no libsqlite3 on this machine');
  });

  final workIndex = arguments.indexOf('--work');
  final work = Directory(
    workIndex >= 0 && arguments.length > workIndex + 1
        ? arguments[workIndex + 1]
        : '/tmp/sakina-live-packs',
  );
  if (work.existsSync()) work.deleteSync(recursive: true);
  work.createSync(recursive: true);

  final catalogUrl = Uri.parse(
    'https://bixel-studio.pages.dev/packs/index.json',
  );
  final http = HttpPackGet();

  // 1. The catalog, from the CDN, through the same parser the app uses.
  final body = await _fetchText(catalogUrl);
  final catalog = PackCatalog.parse(body);
  stdout.writeln(
    'catalog: ${catalog.packs.length} pack(s), schema ${catalog.schema}, '
    'updated ${catalog.updatedAt}',
  );
  for (final pack in catalog.packs) {
    stdout.writeln(
      '  ${pack.id}: ${pack.nameAr} · ${pack.sizeBytes} bytes · '
      'sha256 ${pack.sha256.substring(0, 12)}… · ${pack.url}',
    );
  }

  // 2. Download, verify and install each pack, exactly as the app does.
  final store = PackStore(root: Directory('${work.path}/packs'));
  final downloader = PackDownloader(
    get: http.call,
    directory: Directory('${work.path}/packs'),
  );
  final databases = <String>[];
  for (final pack in catalog.packs) {
    var lastPercent = -1;
    final file = await downloader.download(
      pack,
      onProgress: (received, total) {
        final percent = total == 0 ? 100 : (received * 100) ~/ total;
        if (percent == lastPercent) return;
        lastPercent = percent;
      },
    );
    stdout.writeln(
      'downloaded ${pack.id}: ${file.lengthSync()} bytes '
      '(catalog said ${pack.sizeBytes})',
    );
    final installed = await store.install(pack, file);
    final db = store.databaseFile(pack.id, pack: installed);
    if (db == null || !db.existsSync()) {
      stderr.writeln('MISSING database for ${pack.id}');
      exitCode = 1;
      continue;
    }
    stdout.writeln(
      'installed ${installed.id} v${installed.version}: '
      '${db.path} (${db.lengthSync()} bytes, '
      'catalog unpacked ${pack.unpackedBytes})',
    );
    databases.add(db.path);
  }

  final installed = await store.installed();
  stdout.writeln(
    'registry: ${installed.length} pack(s) — '
    '${installed.map((pack) => '${pack.id}@${pack.version}').join(', ')}',
  );

  // 3. Read tafsir out of the installed packs.
  final library = TafsirLibrary.fromDatabases(<Database>[
    for (final path in databases) sqlite3.open(path, mode: OpenMode.readOnly),
  ]);
  stdout.writeln(
    'editions: ${library.editions.map((edition) => '${edition.id} (${edition.nameAr})').join(', ')}',
  );
  const samples = <(int, int)>[(1, 1), (2, 255), (112, 1)];
  for (final edition in library.editions) {
    for (final (sura, aya) in samples) {
      final text = library.textFor(editionId: edition.id, sura: sura, aya: aya);
      stdout.writeln(
        '  ${edition.id} $sura:$aya -> '
        '${text == null ? 'NO ROW' : '${text.length} chars: ${_first(text)}'}',
      );
    }
  }
  library.dispose();
}

String _first(String text) {
  final line = text.replaceAll('\n', ' ').trim();
  return line.length <= 70 ? line : '${line.substring(0, 70)}…';
}

Future<String> _fetchText(Uri url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final request = await client.getUrl(url);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw StateError('catalog answered ${response.statusCode}');
    }
    return await response.transform(const SystemEncoding().decoder).join();
  } finally {
    client.close(force: true);
  }
}
