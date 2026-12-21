import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/core/database/app_database.dart';
import 'package:framelab/features/catalog/data/drift_catalog_repository.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';
import 'package:framelab/features/editorial/data/bundled_catalog_bootstrap.dart';
import 'package:framelab/features/editorial/domain/catalog_quality_validation.dart';
import 'package:framelab/features/editorial/domain/editorial_package.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const packagePath = 'editorial/catalog/package.json';

  const a1Ids = <String>{
    'editorial-exposure-read-histogram-highlights',
    'editorial-exposure-compensate-backlight',
    'editorial-exposure-protect-important-highlights',
    'editorial-exposure-bracket-static-contrast',
    'editorial-exposure-spot-meter-reference-tone',
    'editorial-exposure-ettr-without-clipping',
    'editorial-exposure-lock-repeatable-comparison',
    'editorial-exposure-manual-panorama-consistency',
  };

  late String source;
  late Map<String, dynamic> root;
  late Directory temporaryDirectory;

  setUpAll(() async {
    source = await File(packagePath).readAsString();
    root = jsonDecode(source) as Map<String, dynamic>;
  });

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'framelab-step9c-a1-',
    );
  });

  tearDown(() => temporaryDirectory.delete(recursive: true));

  test('A1 ships exactly eight published exposure additions', () {
    final contents = (root['contents'] as List).cast<Map<String, dynamic>>();

    final byId = <String, Map<String, dynamic>>{
      for (final content in contents) content['id'] as String: content,
    };

    expect(root['packageVersion'], bundledCatalogPackageVersion);
    expect(byId.keys, containsAll(a1Ids));

    for (final id in a1Ids) {
      final content = byId[id]!;

      expect(content['editorialStatus'], 'published');
      expect(content['category'], 'exposure');
      expect(content['version'], greaterThanOrEqualTo(1));

      final translations = (content['translations'] as List)
          .cast<Map<String, dynamic>>();

      expect(
        translations.map((translation) => translation['locale']).toSet(),
        CatalogQualityValidator.requiredLocales,
      );

      expect(
        translations.every(
          (translation) =>
              translation['status'] == 'published' &&
              translation['sourceVersion'] == content['version'] &&
              (translation['reviewedAt'] as String?)?.isNotEmpty == true,
        ),
        isTrue,
      );
    }
  });

  test(
    'A1 introduces advanced content and several supported content types',
    () {
      final contents = (root['contents'] as List).cast<Map<String, dynamic>>();

      final a1 = contents
          .where((content) => a1Ids.contains(content['id']))
          .toList();

      final tags = (root['tags'] as List).cast<Map<String, dynamic>>();

      final advanced = tags.singleWhere((tag) => tag['id'] == 'tag-advanced');

      expect(advanced['code'], 'advanced');

      expect(
        (advanced['labels'] as Map).keys.toSet(),
        CatalogQualityValidator.requiredLocales,
      );

      expect(
        a1.where((content) => content['difficulty'] == 'advanced').length,
        greaterThanOrEqualTo(2),
      );

      expect(
        a1.map((content) => content['type']).toSet().length,
        greaterThanOrEqualTo(5),
      );
    },
  );

  test(
    'expanded catalog passes production quality gates and reaches 38 published',
    () async {
      final report = await CatalogQualityValidator().validate(
        await EditorialPackage.load(File(packagePath)),
      );

      expect(report.isValid, isTrue, reason: report.render());

      expect(report.counts['published'], 38);
    },
  );

  test('bundled cover alt text uses the local photography glossary', () {
    final assets = (root['assets'] as List).cast<Map<String, dynamic>>();
    final tags = (root['tags'] as List).cast<Map<String, dynamic>>();
    expect(assets, hasLength(6));
    for (final asset in assets) {
      final id = asset['id'] as String;
      final topic = id.substring('asset-cover-'.length);
      final tagsForTopic = tags.singleWhere((tag) => tag['id'] == 'tag-$topic');
      final labels = (tagsForTopic['labels'] as Map).cast<String, String>();
      final alt = (asset['altTexts'] as Map).cast<String, String>();
      expect(alt.keys.toSet(), CatalogQualityValidator.requiredLocales);
      expect(alt['en'], 'Abstract FrameLab cover for $topic.');
      for (final locale in alt.keys.where((locale) => locale != 'en')) {
        expect(
          alt[locale],
          endsWith('${labels[locale]}.'),
          reason: '$id/$locale must use the localized topic',
        );
      }
    }
  });

  test('all A1 records are queryable offline in Italian', () async {
    final database = AppDatabase(
      NativeDatabase(File('${temporaryDirectory.path}/catalog.sqlite')),
    );
    addTearDown(database.close);

    final bootstrap = BundledCatalogBootstrap(
      database,
      textLoader: (_) async => source,
      bytesLoader: (key) => File(key).readAsBytes(),
    );

    await bootstrap.install();

    final repository = DriftCatalogRepository(database);

    for (final id in a1Ids) {
      final content = await repository.getPublishedById(
        id,
        locale: const LocaleCode('it'),
      );

      expect(content, isNotNull, reason: id);

      expect(content!.translation.locale.value, 'it');
    }

    final histogram = await repository.getPage(
      locale: const LocaleCode('it'),
      query: 'istogramma',
      limit: 100,
    );

    expect(
      histogram.items.map((item) => item.item.id),
      contains('editorial-exposure-read-histogram-highlights'),
    );
  });
}
