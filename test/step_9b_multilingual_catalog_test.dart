import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/core/database/app_database.dart';
import 'package:framelab/features/catalog/data/drift_catalog_repository.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';
import 'package:framelab/features/editorial/data/bundled_catalog_bootstrap.dart';
import 'package:framelab/features/editorial/data/editorial_importer.dart';
import 'package:framelab/features/editorial/domain/catalog_quality_validation.dart';
import 'package:framelab/features/editorial/domain/editorial_package.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const packagePath = 'editorial/catalog/package.json';

  late String source;
  late Map<String, dynamic> root;
  late Directory temporaryDirectory;

  List<Map<String, dynamic>> allContents() =>
      (root['contents'] as List).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> publishedContents() => allContents()
      .where((content) => content['editorialStatus'] == 'published')
      .toList();

  int translationCount() => allContents().fold<int>(
    0,
    (sum, content) => sum + (content['translations'] as List<dynamic>).length,
  );

  setUpAll(() async {
    source = await File(packagePath).readAsString();
    root = jsonDecode(source) as Map<String, dynamic>;
  });

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'framelab-step9b-',
    );
  });

  tearDown(() => temporaryDirectory.delete(recursive: true));

  Future<EditorialPackage> loadPackage() =>
      EditorialPackage.load(File(packagePath));

  BundledCatalogBootstrap bootstrap(AppDatabase database, [String? override]) =>
      BundledCatalogBootstrap(
        database,
        textLoader: (_) async => override ?? source,
        bytesLoader: (key) => File(key).readAsBytes(),
      );

  test(
    'real catalog passes deterministic contract and quality gates',
    () async {
      final package = await loadPackage();
      final first = await CatalogQualityValidator().validate(package);
      final second = await CatalogQualityValidator().validate(
        await loadPackage(),
      );

      expect(first.isValid, isTrue, reason: first.render());
      expect(first.render(), second.render());
      expect(first.counts['published'], publishedContents().length);
      expect(publishedContents().length, greaterThanOrEqualTo(30));
    },
  );

  test('published contents have seven locales and unique localized copy', () {
    final titles = <String>{};
    final bodies = <String>{};

    for (final content in publishedContents()) {
      final translations = (content['translations'] as List)
          .cast<Map<String, dynamic>>();

      expect(
        translations.map((value) => value['locale']).toSet(),
        CatalogQualityValidator.requiredLocales,
      );

      for (final translation in translations) {
        final title = translation['title'] as String;
        final body = translation['body'] as String;
        final combined =
            '$title ${translation['summary']} ${translation['body']}';

        expect(
          CatalogQualityValidator.placeholderPattern.hasMatch(combined),
          isFalse,
        );

        expect(
          titles.add('${translation['locale']}|${title.toLowerCase()}'),
          isTrue,
        );

        expect(bodies.add('${translation['locale']}|$body'), isTrue);
      }
    }
  });

  test('core types, levels and normalized tags remain represented', () {
    int count(String field, String value) =>
        publishedContents().where((content) => content[field] == value).length;

    expect(count('type', 'tip'), greaterThanOrEqualTo(8));
    expect(count('type', 'curiosity'), greaterThanOrEqualTo(8));
    expect(count('type', 'idea'), greaterThanOrEqualTo(8));
    expect(count('difficulty', 'beginner'), greaterThanOrEqualTo(8));
    expect(count('difficulty', 'intermediate'), greaterThanOrEqualTo(8));

    final usedTagIds = publishedContents()
        .expand((content) => (content['tags'] as List).cast<String>())
        .toSet();

    final declaredTags = (root['tags'] as List).cast<Map<String, dynamic>>();

    expect(declaredTags.map((tag) => tag['id']).toSet(), usedTagIds);

    expect(
      declaredTags.every(
        (tag) => CatalogQualityValidator.tagCodePattern.hasMatch(
          tag['code'] as String,
        ),
      ),
      isTrue,
    );
  });

  test('assets remain local, rights-verified and fully localized', () async {
    final assets = (root['assets'] as List).cast<Map<String, dynamic>>();

    expect(assets, isNotEmpty);

    for (final asset in assets) {
      expect(asset['licenseType'], 'FrameLab-Proprietary');
      expect(asset['rightsVerification'], 'verified');

      expect(
        (asset['altTexts'] as Map).keys.toSet(),
        CatalogQualityValidator.requiredLocales,
      );

      expect(await File('editorial/catalog/${asset['path']}').exists(), isTrue);
    }
  });

  test(
    'bootstrap imports current bundle and second import is idempotent',
    () async {
      final database = AppDatabase(
        NativeDatabase(File('${temporaryDirectory.path}/catalog.sqlite')),
      );
      addTearDown(database.close);

      final expectedContents = allContents().length;
      final first = await bootstrap(database).install();
      final second = await bootstrap(database).install();

      expect(first.inserted, expectedContents);
      expect(second.unchanged, expectedContents);

      expect(await database.contentItems.count().getSingle(), expectedContents);

      expect(
        await database.contentTranslations.count().getSingle(),
        translationCount(),
      );

      final repository = DriftCatalogRepository(database);

      expect(
        await repository.getPublished(locale: const LocaleCode('it')),
        hasLength(publishedContents().length),
      );
    },
  );

  test(
    'bootstrap rejects an invalid contract without altering installed catalog',
    () async {
      final database = AppDatabase(
        NativeDatabase(File('${temporaryDirectory.path}/rollback.sqlite')),
      );
      addTearDown(database.close);

      await bootstrap(database).install();

      final invalid = jsonDecode(source) as Map<String, dynamic>;
      invalid['formatVersion'] = 'invalid';

      await expectLater(
        bootstrap(database, jsonEncode(invalid)).install(),
        throwsA(isA<EditorialImportException>()),
      );

      expect(
        await database.contentItems.count().getSingle(),
        allContents().length,
      );
    },
  );

  test(
    'multilingual FTS and deterministic pagination work with current bundle',
    () async {
      final database = AppDatabase(
        NativeDatabase(File('${temporaryDirectory.path}/search.sqlite')),
      );
      addTearDown(database.close);

      await bootstrap(database).install();
      final repository = DriftCatalogRepository(database);

      final histogram = await repository.getPage(
        locale: const LocaleCode('it'),
        query: 'istogramma',
        limit: 100,
      );
      expect(histogram.items, isNotEmpty);

      final exposure = await repository.getPage(
        locale: const LocaleCode('it'),
        query: 'esposizione',
        limit: 100,
      );
      expect(exposure.items, isNotEmpty);

      final firstPage = await repository.getPage(
        locale: const LocaleCode('en'),
        limit: 7,
      );

      final secondPage = await repository.getPage(
        locale: const LocaleCode('en'),
        limit: 7,
        offset: 7,
      );

      expect(firstPage.hasMore, isTrue);

      expect(
        firstPage.items
            .map((item) => item.item.id)
            .toSet()
            .intersection(secondPage.items.map((item) => item.item.id).toSet()),
        isEmpty,
      );
    },
  );

  test(
    'fallback stays available and needsReview draft remains hidden',
    () async {
      final database = AppDatabase(
        NativeDatabase(File('${temporaryDirectory.path}/fallback.sqlite')),
      );
      addTearDown(database.close);

      await bootstrap(database).install();
      final repository = DriftCatalogRepository(database);

      final fallback = await repository.getPublishedById(
        'seed-exposure-triangle-basics',
        locale: const LocaleCode('nl'),
      );

      expect(fallback?.translation.locale.value, 'en');

      expect(
        await repository.getPublishedById(
          'editorial-draft-reflection-study',
          locale: const LocaleCode('en'),
        ),
        isNull,
      );

      expect(
        await repository.getPublished(locale: const LocaleCode('en')),
        hasLength(publishedContents().length),
      );
    },
  );
}
