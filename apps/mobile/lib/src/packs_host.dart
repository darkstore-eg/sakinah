import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakina_content_packs/sakina_content_packs.dart';

/// The packs and the tafsir, as the app uses them.
///
/// One object owns both: the catalog on the CDN, the packs on the device,
/// the tafsir the APK ships, and the reader's chosen tafsir. Every install
/// or removal reloads the tafsir library from the registry, so a pack that
/// was just deleted stops answering on the next ayah instead of at the next
/// launch.
final class PacksHost {
  PacksHost._({
    required this.manager,
    required this.tafsir,
    required this.preference,
  });

  final PackManager manager;

  /// The tafsir texts on the device. Null only when the app has nowhere to
  /// unpack the bundled asset, which is a broken install rather than a
  /// normal state; the Quran screen then offers no tafsir button.
  final TafsirLibrary? tafsir;

  /// Where the reader's chosen tafsir is kept between launches.
  final TafsirPreference preference;

  /// The catalog the app reads. One address, on the studio's CDN; the
  /// packs live beside it.
  static final Uri catalogUrl = Uri.parse(
    const String.fromEnvironment(
      'SAKINA_PACKS_CATALOG',
      defaultValue: 'https://bixel-studio.pages.dev/packs/index.json',
    ),
  );

  /// The tafsir inside the APK: Al-Muyassar, gzipped, 6236 ayat.
  static const String bundledAsset = 'assets/tafsir/muyassar.db.gz';
  static const String bundledFileName = 'tafsir-muyassar.db';

  /// The bytes this build ships. A copy on disk that is not this size is
  /// unpacked again: a truncated copy would answer from a shorter tafsir.
  static const String bundledSha256 =
      '822b7078bdba99e20fb233b850ae99688a65a3b856af170e026a9309e1b9dee7';
  static const int bundledDatabaseBytes = 4354048;

  /// The edition the sheet opens on until the reader picks another.
  static const String bundledEditionId = 'muyassar';

  /// Opens the host: the pack directories, the registry, the bundled
  /// tafsir, and the packs already installed.
  ///
  /// Never throws: a device that cannot give an app-support directory
  /// leaves the app with no packs section rather than no app.
  static Future<PacksHost?> open() async {
    final Directory support;
    try {
      support = await getApplicationSupportDirectory();
    } on Object {
      return null;
    }
    final packsRoot = Directory('${support.path}/packs');
    try {
      await packsRoot.create(recursive: true);
    } on FileSystemException {
      return null;
    }
    final store = PackStore(root: packsRoot);
    final manager = PackManager(
      store: store,
      downloader: PackDownloader(get: HttpPackGet().call, directory: packsRoot),
      catalogUrl: catalogUrl,
      catalogFetch: _fetchCatalog,
      catalogCachePath: '${packsRoot.path}/catalog.json',
    );
    final tafsir = await TafsirLibrary.openBundled(
      loadAsset: rootBundle.load,
      supportDirectory: getApplicationSupportDirectory,
      assetPath: bundledAsset,
      fileName: bundledFileName,
      assetSha256: bundledSha256,
      databaseBytes: bundledDatabaseBytes,
    );
    final host = PacksHost._(
      manager: manager,
      tafsir: tafsir,
      preference: const TafsirPreference(),
    );
    await host.reload();
    return host;
  }

  /// Reads the catalog and re-opens every installed tafsir pack.
  Future<void> reload() async {
    await manager.refresh();
    _applyPacks();
  }

  /// Re-opens the tafsir packs after an install or a removal. The catalog is
  /// not re-fetched: the files on the device are what changed.
  void _applyPacks() {
    final library = tafsir;
    if (library == null) return;
    for (final pack in manager.installedFiles(PackKind.tafsir)) {
      library.addPack(
        packId: pack.id,
        path: pack.path,
        editionId: pack.editionId,
        nameAr: pack.nameAr,
      );
    }
    // A pack that is no longer installed must stop answering.
    final installed = <String>{
      for (final pack in manager.installedFiles(PackKind.tafsir)) pack.id,
    };
    for (final edition in library.editions) {
      final packId = edition.packId;
      if (packId != null && !installed.contains(packId)) {
        library.removePack(packId);
      }
    }
  }

  /// The tafsir choices for the sheet: the bundled text first, then every
  /// tafsir pack the catalog offers, installed or not.
  List<TafsirOption> options() {
    final library = tafsir;
    final options = <TafsirOption>[
      if (library != null)
        for (final edition in library.editions)
          if (edition.isBundled)
            TafsirOption(
              id: edition.id,
              nameAr: edition.nameAr,
              authorAr: edition.authorAr,
              installed: true,
            ),
      for (final state in manager.packs)
        if (state.entry.kind == PackKind.tafsir)
          if (state.entry.edition case final edition?)
            TafsirOption(
              id: edition.id,
              nameAr: edition.nameAr,
              authorAr: edition.authorAr,
              installed: state.isUsable,
              sizeBytes: state.totalBytes,
            ),
    ];
    return options;
  }

  /// The reader's tafsir: what the sheet opens on, and what a fresh sheet
  /// falls back to.
  Future<String> defaultEdition() async {
    final stored = await preference.read();
    final options = this.options();
    for (final option in options) {
      if (option.id == stored && option.installed) return stored!;
    }
    for (final option in options) {
      if (option.installed) return option.id;
    }
    return bundledEditionId;
  }

  Future<void> setDefaultEdition(String id) => preference.write(id);

  /// The text of one ayah, or null when this edition has no row for it or
  /// is not on the device.
  String? textFor({
    required String editionId,
    required int sura,
    required int aya,
  }) {
    final library = tafsir;
    if (library == null) return null;
    return library.textFor(editionId: editionId, sura: sura, aya: aya);
  }

  /// The run of ayat an edition's text covers, when it explains a group of
  /// them together. Null when the text is this ayah's alone.
  ({int from, int to})? coveredAyat({
    required String editionId,
    required int sura,
    required int aya,
  }) {
    return tafsir?.coveredAyat(editionId: editionId, sura: sura, aya: aya);
  }

  /// The credit line for one edition, for «عن التطبيق».
  TafsirEdition? edition(String id) => tafsir?.edition(id);

  void dispose() {
    manager.dispose();
    tafsir?.dispose();
  }

  static Future<String> _fetchCatalog(Uri url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(url);
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw PackException(
          PackProblem.catalogUnreachable,
          'ملف الكتالوج مش موجود على السيرفر (${response.statusCode}).',
        );
      }
      return await response.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }
}

/// Where the reader's chosen tafsir lives between launches.
final class TafsirPreference {
  const TafsirPreference();

  static const String _key = 'sakina.tafsir.edition';

  Future<String?> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key);
    } on Object {
      return null;
    }
  }

  Future<void> write(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, id);
    } on Object {
      // A preference that cannot be stored costs the reader one tap, not
      // the feature.
    }
  }
}
