import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the rule that test data can never become content, and that the
/// package cannot reach a network.
void main() {
  final packageRoot = Directory.current;
  final libFiles = Directory('${packageRoot.path}/lib')
      .listSync(recursive: true)
      .whereType<File>()
      .toList();

  test('lib/ holds no dataset document', () {
    final documents = libFiles
        .where((file) => file.path.endsWith('.json'))
        .map((file) => file.path)
        .toList();
    expect(documents, isEmpty);
  });

  test('lib/ holds no fixture record', () {
    const markers = [
      'test:1',
      'test:3',
      'مصدر تجريبي',
      'عالِم تجريبي',
      'نَصٌّ تَجْرِيبِيٌّ',
    ];
    for (final file in libFiles.where((f) => f.path.endsWith('.dart'))) {
      final source = file.readAsStringSync();
      for (final marker in markers) {
        expect(
          source.contains(marker),
          isFalse,
          reason: '${file.path} فيه $marker',
        );
      }
    }
  });

  test('the package carries no network client and no key', () {
    // io.dart is the file-system adapter the app opts into and library.dart
    // reads bundled assets; everything else must be pure Dart with no way to
    // reach a network.
    for (final file in libFiles.where((f) => f.path.endsWith('.dart'))) {
      if (file.path.endsWith('/io.dart')) continue;
      if (file.path.endsWith('/library.dart')) continue;
      final source = file.readAsStringSync();
      for (final forbidden in [
        'package:http/',
        'dart:io',
        'HttpClient',
        'dart:html',
      ]) {
        expect(
          source.contains(forbidden),
          isFalse,
          reason: '${file.path} فيه $forbidden',
        );
      }
      for (final secret in ['X-API-Key', 'api_key', 'Authorization']) {
        expect(
          source.toLowerCase().contains(secret.toLowerCase()),
          isFalse,
          reason: '${file.path} فيه $secret',
        );
      }
    }
  });

  test('no hadith dataset ships in this branch', () {
    // The data arrives as its own bundled dataset in a later change, with
    // its provenance and its checks. Until then nothing here may carry text.
    final pubspec = File('${packageRoot.path}/pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('assets/hadith'), isFalse);
    expect(Directory('${packageRoot.path}/assets').existsSync(), isFalse);
  });

  test('the app ships no hadith dataset of its own', () {
    final appLib = Directory('${packageRoot.path}/../../apps/mobile/lib');
    if (!appLib.existsSync()) return;
    final assets = Directory('${packageRoot.path}/../../apps/mobile/assets');
    if (assets.existsSync()) {
      final documents = assets
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .map((file) => file.path)
          .toList();
      expect(documents, isEmpty, reason: 'التطبيق فيه ملف بيانات حديث');
    }
    for (final file
        in appLib
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))) {
      final source = file.readAsStringSync();
      expect(
        source.contains('arabic_text'),
        isFalse,
        reason: '${file.path} فيه نص حديث',
      );
    }
  });
}
