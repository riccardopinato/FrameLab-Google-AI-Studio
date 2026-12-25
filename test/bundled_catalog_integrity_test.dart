import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/core/database/app_database.dart';
import 'package:framelab/features/editorial/data/bundled_catalog_bootstrap.dart';
import 'package:framelab/features/editorial/data/editorial_importer.dart';
import 'package:framelab/features/editorial/domain/editorial_package.dart';

const _savedContent = 'seed-exposure-triangle-basics';
const _deletedContent = 'seed-golden-hour-portraits';
const _searchContent = 'seed-leading-lines-composition';
const _otherContent = 'seed-low-light-stability';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String source;
  late AppDatabase db;
  late BundledCatalogBootstrap bootstrap;
  late int loads;

  setUp(() async {
    source = await File(bundledCatalogPackageAsset).readAsString();
    db = AppDatabase(NativeDatabase.memory());
    loads = 0;
    bootstrap = BundledCatalogBootstrap(
      db,
      textLoader: (_) async {
        loads++;
        return source;
      },
      bytesLoader: (key) => File(key).readAsBytes(),
      useInstallCache: true,
    );
    addTearDown(db.close);
  });

  test('compact bundle identity matches the real versioned asset', () {
    EditorialPackage parse(String value) => EditorialPackage.fromJson(
      value,
      assetLoader: (_) async => const [],
    );
    expect(bundledCatalogIdentityMatches(parse(source)), isTrue);
    final altered = jsonDecode(source) as Map<String, dynamic>;
    (altered['contents'] as List).removeLast();
    expect(bundledCatalogIdentityMatches(parse(jsonEncode(altered))), isFalse);
  });

  Future<void> putPersonalData() async {
    await db.into(db.collections).insert(
      CollectionsCompanion.insert(
        id: 'my-collection',
        name: 'Practice',
        createdAtUtcMs: 1,
        updatedAtUtcMs: 1,
      ),
    );
    await db.into(db.savedItems).insert(
      SavedItemsCompanion.insert(
        id: 'my-save',
        contentId: _savedContent,
        collectionId: const Value('my-collection'),
        note: const Value('my private note'),
        status: 'tried',
        savedAtUtcMs: 1,
        updatedAtUtcMs: 2,
      ),
    );
    await db.into(db.userProfiles).insert(
      UserProfilesCompanion.insert(
        id: 'my-profile',
        skillLevel: 'advanced',
        preferredLocale: 'it',
        themePreference: 'dark',
        createdAtUtcMs: 1,
        updatedAtUtcMs: 2,
      ),
    );
  }

  Future<int> searchRows(String id) async =>
      (await db.customSelect(
        'SELECT COUNT(*) AS n FROM content_search WHERE content_id = ?',
        variables: [Variable.withString(id)],
      ).getSingle()).read<int>('n');

  Future<ContentTranslation?> translation(String id, String locale) =>
      (db.select(db.contentTranslations)..where(
        (row) => row.contentId.equals(id) & row.locale.equals(locale),
      )).getSingleOrNull();

  test('partial restore is repaired despite unchanged global count', () async {
    final initial = await bootstrap.install();
    expect(initial.inserted, 39);
    await putPersonalData();
    final savedBefore = await db.select(db.savedItems).getSingle();
    final collectionBefore = await db.select(db.collections).getSingle();
    final profileBefore = (await db.customSelect(
      'SELECT * FROM user_profiles',
    ).getSingle()).data;

    // Replace an unrelated unsaved content ID with a foreign one so the old
    // COUNT-based cache would still accept this incomplete restore.
    await db.customStatement(
      '''
      INSERT INTO content_items(
        id, type, primary_category, difficulty, premium, canonical_locale,
        editorial_status, version, created_at_utc_ms, updated_at_utc_ms
      )
      SELECT 'other-content', type, primary_category, difficulty, premium,
        canonical_locale, 'needsReview', version, created_at_utc_ms, updated_at_utc_ms
      FROM content_items WHERE id = ?
      ''',
      [_deletedContent],
    );
    await (db.delete(db.contentItems)..where(
      (row) => row.id.equals(_deletedContent),
    )).go();
    final total = await db.customSelect(
      'SELECT COUNT(*) AS n FROM content_items',
    ).getSingle();
    expect(total.read<int>('n'), initial.inserted);

    await (db.delete(db.contentTranslations)..where(
      (row) => row.contentId.equals(_savedContent) & row.locale.equals('de'),
    )).go();
    await (db.update(db.contentTranslations)..where(
      (row) => row.contentId.equals(_savedContent) & row.locale.equals('it'),
    )).write(const ContentTranslationsCompanion(
      translationStatus: Value('needsReview'),
    ));
    final heldBefore = await translation(_savedContent, 'it');

    await (db.update(db.contentTranslations)..where(
      (row) => row.contentId.equals(_otherContent) & row.locale.equals('de'),
    )).write(const ContentTranslationsCompanion(
      sourceVersion: Value(2),
      translationStatus: Value('outdated'),
    ));
    await db.customStatement(
      'DELETE FROM content_search WHERE content_id = ?',
      [_searchContent],
    );
    expect(await searchRows(_searchContent), 0);
    // A prior rights restriction is not promoted by a same-bundle repair.
    await db.update(db.contentSources).write(
      const ContentSourcesCompanion(rightsStatus: Value('restricted')),
    );
    final sourceBefore = await db.select(db.contentSources).getSingle();

    final repaired = await bootstrap.install();
    expect(loads, 2);
    expect(repaired.inserted, 1);
    expect(repaired.updated, 3);
    expect(
      (await (db.select(db.contentItems)..where(
        (row) => row.id.equals(_deletedContent),
      )).getSingle()).id,
      _deletedContent,
    );
    expect(
      (await (db.select(db.contentItems)..where(
        (row) => row.id.equals('other-content'),
      )).getSingle()).id,
      'other-content',
    );
    final restored = await translation(_savedContent, 'de');
    expect(restored?.sourceVersion, 3);
    expect(restored?.translationStatus, 'published');
    expect(await translation(_savedContent, 'it'), heldBefore);
    expect((await translation(_otherContent, 'de'))?.sourceVersion, 3);
    expect(await searchRows(_searchContent), 1);
    expect(await db.select(db.contentSources).getSingle(), sourceBefore);
    expect(await db.select(db.savedItems).getSingle(), savedBefore);
    expect(await db.select(db.collections).getSingle(), collectionBefore);
    // Compare every persisted column by value, including serialized lists.
    final profileAfter = (await db.customSelect(
      'SELECT * FROM user_profiles',
    ).getSingle()).data;
    expect(profileAfter, equals(profileBefore));

    // Check that the FTS row contains actual searchable text, not just its ID.
    final english = (await translation(_searchContent, 'en'))!;
    final word = RegExp(r'[A-Za-z]{4,}').firstMatch(english.title)!.group(0)!;
    final hits = await db.customSelect(
      'SELECT content_id FROM content_search '
      'WHERE content_search MATCH ? AND content_id = ?',
      variables: [Variable.withString('"$word"'), Variable.withString(_searchContent)],
    ).get();
    expect(hits, hasLength(1));

    final next = await bootstrap.install();
    expect(next.unchanged, initial.inserted);
    expect((next.inserted, next.updated), (0, 0));
    expect(loads, 2, reason: 'Intact cache must not reload the bundle');
    expect(await db.select(db.savedItems).getSingle(), savedBefore);
  });

  test('newer content is not downgraded during recovery', () async {
    final first = await bootstrap.install();
    await putPersonalData();
    await (db.update(db.contentItems)..where(
      (row) => row.id.equals(_otherContent),
    )).write(const ContentItemsCompanion(version: Value(4)));
    // A newer item alone is outside the older bundle's authority.
    expect((await bootstrap.install()).unchanged, first.inserted);
    expect(loads, 1);
    await (db.delete(db.contentTranslations)..where(
      (row) => row.contentId.equals(_savedContent) & row.locale.equals('de'),
    )).go();
    await expectLater(
      bootstrap.install(),
      throwsA(isA<EditorialImportException>()),
    );
    expect(
      (await (db.select(db.contentItems)..where(
        (row) => row.id.equals(_otherContent),
      )).getSingle()).version,
      4,
    );
    expect(await translation(_savedContent, 'de'), isNull);
    expect((await db.select(db.savedItems).getSingle()).note, 'my private note');
  });

  test('unrepairable old review status rolls back the whole repair', () async {
    await bootstrap.install();
    await putPersonalData();
    await (db.update(db.contentTranslations)..where(
      (row) => row.contentId.equals(_otherContent) & row.locale.equals('de'),
    )).write(const ContentTranslationsCompanion(
      sourceVersion: Value(2),
      translationStatus: Value('needsReview'),
    ));
    final heldBefore = await translation(_otherContent, 'de');
    await (db.delete(db.contentTranslations)..where(
      (row) => row.contentId.equals(_savedContent) & row.locale.equals('de'),
    )).go();
    await expectLater(bootstrap.install(), throwsStateError);
    expect(await translation(_otherContent, 'de'), heldBefore);
    expect(await translation(_savedContent, 'de'), isNull);
    expect((await db.select(db.savedItems).getSingle()).note, 'my private note');
  });
}
