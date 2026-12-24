import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/core/database/app_database.dart' show AppDatabase;
import 'package:framelab/features/catalog/data/drift_catalog_repository.dart';
import 'package:framelab/features/editorial/data/bundled_catalog_bootstrap.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';
import 'package:framelab/features/home/domain/recommendation_engine.dart';
import 'package:framelab/features/profile/domain/user_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2025);
  LocalizedContent item(
    String id, {
    String tag = 'landscape',
    Difficulty difficulty = Difficulty.beginner,
  }) => LocalizedContent(
    item: ContentItem(
      id: id,
      type: ContentType.idea,
      primaryCategory: tag,
      difficulty: difficulty,
      premium: false,
      canonicalLocale: const LocaleCode('en'),
      editorialStatus: EditorialStatus.published,
      version: 1,
      createdAt: now,
      updatedAt: now,
    ),
    translation: ContentTranslation(
      id: 't$id',
      contentId: id,
      locale: const LocaleCode('en'),
      title: id,
      summary: 's',
      body: 'b',
      status: TranslationStatus.published,
      method: TranslationMethod.human,
      sourceVersion: 1,
      createdAt: now,
      updatedAt: now,
    ),
    tags: [Tag(id: tag, code: tag)],
  );
  final profile = UserProfile(
    id: 'p',
    skillLevel: SkillLevel.beginner,
    languageMode: LanguageMode.device,
    themePreference: ThemePreference.system,
    preferredTopics: ['landscape'],
    createdAt: now,
    updatedAt: now,
  );
  test('is deterministic and prioritizes interests', () {
    final e = RecommendationEngine();
    final r = e.recommend(
      contents: [
        item('b', tag: 'portrait'),
        item('a'),
      ],
      profile: profile,
      locale: const LocaleCode('en'),
    );
    expect(r.first.content.item.id, 'a');
    expect(r.first.reasons, contains(RecommendationReason.interest));
  });
  test('deduplicates and stable ties', () {
    final r = RecommendationEngine().recommend(
      contents: [
        item('b', tag: 'x'),
        item('a', tag: 'x'),
        item('a', tag: 'x'),
      ],
      profile: null,
      locale: const LocaleCode('it'),
    );
    expect(r.map((x) => x.content.item.id), ['a', 'b']);
  });
  test('advanced exact-level items beat beginner and intermediate items', () {
    final advanced = UserProfile(
      id: 'advanced',
      skillLevel: SkillLevel.advanced,
      languageMode: LanguageMode.device,
      themePreference: ThemePreference.system,
      createdAt: now,
      updatedAt: now,
    );
    final rows = const RecommendationEngine().recommend(
      contents: [
        item('a-beginner'),
        item('b-intermediate', difficulty: Difficulty.intermediate),
        item('z-advanced', difficulty: Difficulty.advanced),
      ],
      profile: advanced,
      locale: const LocaleCode('en'),
    );
    expect(rows.map((row) => row.content.item.id),
        ['z-advanced', 'b-intermediate', 'a-beginner']);
    expect(rows.first.reasons, contains(RecommendationReason.level));
    expect(rows.skip(1).expand((row) => row.reasons),
        isNot(contains(RecommendationReason.level)));
  });

  test('equipment is a reason only when a specific editorial tag exists', () {
    final equipped = UserProfile(
      id: 'gear',
      skillLevel: SkillLevel.beginner,
      languageMode: LanguageMode.device,
      themePreference: ThemePreference.system,
      cameraBodies: ['mirrorless'],
      lenses: ['prime'],
      smartphones: ['iphone'],
      createdAt: now,
      updatedAt: now,
    );
    final rows = const RecommendationEngine().recommend(
      contents: [item('generic', tag: 'exposure'), item('specific', tag: 'prime')],
      profile: equipped,
      locale: const LocaleCode('en'),
    );
    expect(rows.first.content.item.id, 'specific');
    expect(rows.first.reasons, contains(RecommendationReason.equipment));
    expect(rows.last.reasons, isNot(contains(RecommendationReason.equipment)));
  });

  test('bundled ideas and ranking follow the actual editorial taxonomy', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await BundledCatalogBootstrap(
      database,
      textLoader: (path) => File(path).readAsString(),
      bytesLoader: (path) => File(path).readAsBytes(),
    ).install();
    final published = await DriftCatalogRepository(database).getPublished(
      locale: const LocaleCode('en'),
    );
    final photographer = UserProfile(
      id: 'actual-taxonomy',
      skillLevel: SkillLevel.advanced,
      languageMode: LanguageMode.device,
      themePreference: ThemePreference.system,
      preferredTopics: ['street'],
      learningGoals: ['editing'],
      cameraBodies: ['mirrorless'],
      lenses: ['prime'],
      smartphones: ['iphone'],
      createdAt: now,
      updatedAt: now,
    );
    final engine = RecommendationEngine();
    final all = engine.recommend(
      contents: published,
      profile: photographer,
      locale: const LocaleCode('en'),
      limit: published.length,
    );
    final byId = {for (final row in all) row.content.item.id: row};
    expect(
      byId['editorial-urban-layer-hunt']!.reasons,
      contains(RecommendationReason.interest),
    );
    for (final id in [
      'editorial-selection-pair-compare',
      'editorial-nondestructive-edit',
    ]) {
      expect(byId[id]!.reasons, contains(RecommendationReason.goal));
    }
    for (final id in [
      'seed-lens-cleaning-checklist',
      'editorial-preflight-camera-check',
    ]) {
      expect(byId[id]!.reasons, isNot(contains(RecommendationReason.goal)));
    }
    final exactLevel = all.where(
      (row) => row.reasons.contains(RecommendationReason.level),
    ).toList();
    expect(exactLevel, hasLength(2));
    expect(
      exactLevel.map((row) => row.content.item.difficulty),
      everyElement(Difficulty.advanced),
    );
    expect(all.expand((row) => row.reasons),
        isNot(contains(RecommendationReason.equipment)));
    final ideas = engine.recommendIdeas(
      contents: published,
      profile: photographer,
      locale: const LocaleCode('en'),
      limit: published.length,
    );
    expect(ideas.first.content.item.id, 'editorial-urban-layer-hunt');
    expect(ideas.map((row) => row.content.item.type).toSet(),
        {ContentType.idea, ContentType.challenge});
    expect(ideas.map((row) => row.content.item.id),
        isNot(contains('editorial-draft-reflection-study')));
  });
}
