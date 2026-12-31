import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_content_packs/sakina_content_packs.dart';

const _sha = 'b25d7e22607d9c5f57c134b2abafa6e0f2c72239c36392dddcaabc8d194aebde';

String catalogJson({String schema = '1', String extra = ''}) =>
    jsonEncode(<String, Object?>{
      'schema': int.parse(schema),
      'updated_at': '2026-12-31',
      'packs': <Object?>[
        <String, Object?>{
          'id': 'tafsir-saadi',
          'name': 'تفسير السعدي',
          'description': 'تيسير الكريم الرحمن',
          'kind': 'tafsir',
          'format': 'sqlite-gz',
          'version': '1.0.0',
          'size': 4765492,
          'unpacked_size': 49389568,
          'sha256': _sha,
          'url': 'https://bixel-studio.pages.dev/packs/tafsir-saadi.db.gz',
          'books': <String>[],
          'edition': <String, Object?>{
            'id': 'saadi',
            'name_ar': 'تفسير السعدي',
            'author_ar': 'السعدي',
          },
          if (extra.isNotEmpty) 'extra': extra,
        },
        <String, Object?>{
          'id': 'tafsir-ibn-kathir',
          'name': 'تفسير ابن كثير',
          'kind': 'tafsir',
          'version': '1.0.0',
          'size': 10591398,
          'sha256': _sha,
          'url': 'https://bixel-studio.pages.dev/packs/tafsir-ibn-kathir.db.gz',
        },
      ],
    });

void main() {
  test('reads the packs, their sizes, and the edition inside each', () {
    final catalog = PackCatalog.parse(catalogJson());
    expect(catalog.packs, hasLength(2));
    final saadi = catalog.byId('tafsir-saadi');
    expect(saadi, isNotNull);
    expect(saadi!.nameAr, 'تفسير السعدي');
    expect(saadi.sizeBytes, 4765492);
    expect(saadi.unpackedBytes, 49389568);
    expect(saadi.kind, PackKind.tafsir);
    expect(saadi.isCompressed, isTrue);
    expect(saadi.unpackedFileName, 'tafsir-saadi.db');
    expect(saadi.edition?.id, 'saadi');
    // A pack that leaves the format out is still compressed by its name.
    expect(catalog.byId('tafsir-ibn-kathir')!.isCompressed, isTrue);
  });

  test(
    'an entry whose bytes cannot be checked is dropped, not the catalog',
    () {
      final document = jsonDecode(catalogJson()) as Map<String, Object?>;
      (document['packs']! as List<Object?>).add(<String, Object?>{
        'id': 'tafsir-broken',
        'name': 'حزمة بايظة',
        'version': '1.0.0',
        'size': 100,
        'sha256': 'not-a-digest',
        'url': 'https://example.org/x.db.gz',
      });
      (document['packs']! as List<Object?>).add(<String, Object?>{
        'id': 'tafsir-http',
        'name': 'حزمة على HTTP',
        'version': '1.0.0',
        'size': 100,
        'sha256': _sha,
        'url': 'http://example.org/x.db.gz',
      });
      final catalog = PackCatalog.parse(jsonEncode(document));
      expect(catalog.packs.map((pack) => pack.id), <String>[
        'tafsir-saadi',
        'tafsir-ibn-kathir',
      ]);
    },
  );

  test('a repeated id is listed once', () {
    final document = jsonDecode(catalogJson()) as Map<String, Object?>;
    final packs = document['packs']! as List<Object?>;
    packs.add(packs.first);
    final catalog = PackCatalog.parse(jsonEncode(document));
    expect(
      catalog.packs.where((pack) => pack.id == 'tafsir-saadi'),
      hasLength(1),
    );
  });

  test('an empty pack list is an answer, not a failure', () {
    final catalog = PackCatalog.parse('{"schema":1,"packs":[]}');
    expect(catalog.packs, isEmpty);
  });

  test('a catalog from the future is refused rather than guessed at', () {
    expect(
      () => PackCatalog.parse(catalogJson(schema: '2')),
      throwsA(
        isA<PackException>().having(
          (error) => error.problem,
          'problem',
          PackProblem.catalogUnreadable,
        ),
      ),
    );
  });

  test('a page that is not JSON is refused', () {
    expect(
      () => PackCatalog.parse('<!doctype html><html></html>'),
      throwsA(isA<PackException>()),
    );
  });
}
