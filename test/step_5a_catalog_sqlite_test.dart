import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/core/database/app_database.dart';
import 'package:framelab/features/catalog/data/drift_catalog_repository.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';

const _now = 1704067200000;

AppDatabase _db() => AppDatabase(NativeDatabase.memory());

class _ReadSnapshotTrace extends QueryInterceptor {
  final reads = <QueryExecutor>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    reads.add(executor);
    return super.runSelect(executor, statement, args);
  }
}


AppDatabase _v2Db() => AppDatabase(
  NativeDatabase.memory(
    setup: (database) {
      database
        ..execute('''CREATE TABLE content_items (
          id TEXT NOT NULL PRIMARY KEY,
          type TEXT NOT NULL,
          primary_category TEXT NOT NULL,
          difficulty TEXT NOT NULL,
          premium INTEGER NOT NULL CHECK (premium IN (0, 1)),
          canonical_locale TEXT NOT NULL,
          editorial_status TEXT NOT NULL,
          version INTEGER NOT NULL,
          created_at_utc_ms INTEGER NOT NULL,
          updated_at_utc_ms INTEGER NOT NULL,
          published_at_utc_ms INTEGER
        )''')
        ..execute('''CREATE TABLE content_translations (
          id TEXT NOT NULL PRIMARY KEY,
          content_id TEXT NOT NULL REFERENCES content_items(id) ON DELETE CASCADE,
          locale TEXT NOT NULL CHECK (length(locale) > 0),
          title TEXT NOT NULL,
          summary TEXT NOT NULL,
          body TEXT NOT NULL,
          translation_status TEXT NOT NULL,
          translation_method TEXT NOT NULL,
          source_version INTEGER NOT NULL,
          reviewed_at_utc_ms INTEGER,
          created_at_utc_ms INTEGER NOT NULL,
          updated_at_utc_ms INTEGER NOT NULL,
          UNIQUE(content_id, locale)
        )''')
        ..execute('''CREATE TABLE content_sources (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          author TEXT,
          publisher TEXT,
          publication_year INTEGER,
          source_uri TEXT,
          original_locale TEXT NOT NULL,
          license_type TEXT NOT NULL,
          license_reference TEXT,
          attribution_text TEXT,
          rights_status TEXT NOT NULL,
          created_at_utc_ms INTEGER NOT NULL,
          updated_at_utc_ms INTEGER NOT NULL
        )''')
        ..execute('''CREATE TABLE content_item_sources (
          content_id TEXT NOT NULL REFERENCES content_items(id) ON DELETE CASCADE,
          source_id TEXT NOT NULL REFERENCES content_sources(id) ON DELETE RESTRICT,
          PRIMARY KEY(content_id, source_id)
        )''')
        ..execute('''CREATE TABLE tags (
          id TEXT NOT NULL PRIMARY KEY,
          code TEXT NOT NULL UNIQUE
        )''')
        ..execute('''CREATE TABLE tag_translations (
          tag_id TEXT NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
          locale TEXT NOT NULL,
          label TEXT NOT NULL,
          PRIMARY KEY(tag_id, locale)
        )''')
        ..execute('''CREATE TABLE content_item_tags (
          content_id TEXT NOT NULL REFERENCES content_items(id) ON DELETE CASCADE,
          tag_id TEXT NOT NULL REFERENCES tags(id) ON DELETE RESTRICT,
          PRIMARY KEY(content_id, tag_id)
        )''')
        ..execute('''CREATE TABLE user_profiles (
          id TEXT NOT NULL PRIMARY KEY,
          skill_level TEXT NOT NULL,
          preferred_locale TEXT NOT NULL,
          language_mode TEXT NOT NULL DEFAULT 'device',
          selected_locale TEXT,
          preferred_topics TEXT NOT NULL DEFAULT '[]',
          camera_bodies TEXT NOT NULL DEFAULT '[]',
          lenses TEXT NOT NULL DEFAULT '[]',
          smartphones TEXT NOT NULL DEFAULT '[]',
          learning_goals TEXT NOT NULL DEFAULT '[]',
          theme_preference TEXT NOT NULL,
          created_at_utc_ms INTEGER NOT NULL,
          updated_at_utc_ms INTEGER NOT NULL
        )''')
        ..execute(
          "INSERT INTO content_items VALUES ('legacy', 'tip', 'light', 'beginner', 0, 'en', 'published', 1, $_now, $_now, $_now)",
        )
        ..execute(
          "INSERT INTO content_translations VALUES ('legacy-en', 'legacy', 'en', 'Golden hour legacy', 'Soft summary', 'Warm body', 'published', 'human', 1, NULL, $_now, $_now)",
        )
        ..execute(
          "INSERT INTO content_sources VALUES ('src', 'Manual', 'Author', NULL, NULL, NULL, 'en', 'CC-BY-4.0', NULL, 'Credit', 'publishable', $_now, $_now)",
        )
        ..execute("INSERT INTO content_item_sources VALUES ('legacy', 'src')")
        ..execute("INSERT INTO tags VALUES ('tag-light', 'golden-hour')")
        ..execute(
          "INSERT INTO tag_translations VALUES ('tag-light', 'en', 'Magic light')",
        )
        ..execute(
          "INSERT INTO content_item_tags VALUES ('legacy', 'tag-light')",
        )
        ..execute(
          "INSERT INTO user_profiles VALUES ('profile', 'beginner', 'en', 'manual', 'en', '[\"light\"]', '[]', '[]', '[]', '[]', 'system', $_now, $_now)",
        )
        ..execute('PRAGMA user_version = 2');
    },
  ),
);

ContentItemsCompanion _item(
  String id, {
  String titleKey = 'composition',
  ContentType type = ContentType.tip,
  Difficulty difficulty = Difficulty.beginner,
  bool premium = false,
  EditorialStatus status = EditorialStatus.published,
  int version = 1,
}) => ContentItemsCompanion.insert(
  id: id,
  type: type.name,
  primaryCategory: titleKey,
  difficulty: difficulty.name,
  premium: premium,
  canonicalLocale: 'en',
  editorialStatus: status.name,
  version: version,
  createdAtUtcMs: _now,
  updatedAtUtcMs: _now,
  publishedAtUtcMs: const Value(_now),
);

ContentTranslationsCompanion _translation(
  String id,
  String contentId,
  String locale, {
  required String title,
  String summary = 'neutral summary',
  String body = 'neutral body',
  TranslationStatus status = TranslationStatus.published,
  int sourceVersion = 1,
}) => ContentTranslationsCompanion.insert(
  id: id,
  contentId: contentId,
  locale: locale,
  title: title,
  summary: summary,
  body: body,
  translationStatus: status.name,
  translationMethod: TranslationMethod.human.name,
  sourceVersion: sourceVersion,
  createdAtUtcMs: _now,
  updatedAtUtcMs: _now,
);

Future<void> _source(
  AppDatabase db,
  String contentId, {
  String? sourceId,
  RightsStatus rights = RightsStatus.publishable,
  String license = 'CC-BY-4.0',
}) async {
  final id = sourceId ?? 'source-$contentId';
  await db
      .into(db.contentSources)
      .insert(
        ContentSourcesCompanion.insert(
          id: id,
          title: 'Source $id',
          author: const Value('Author'),
          originalLocale: 'en',
          licenseType: license,
          attributionText: const Value('Attribution'),
          rightsStatus: rights.name,
          createdAtUtcMs: _now,
          updatedAtUtcMs: _now,
        ),
      );
  await db
      .into(db.contentItemSources)
      .insert(
        ContentItemSourcesCompanion.insert(contentId: contentId, sourceId: id),
      );
}

Future<void> _tag(
  AppDatabase db,
  String contentId,
  String code, {
  String? id,
  String en = 'tag label',
  String? it,
}) async {
  final tagId = id ?? 'tag-$code';
  await db.into(db.tags).insert(TagsCompanion.insert(id: tagId, code: code));
  await db
      .into(db.tagTranslations)
      .insert(
        TagTranslationsCompanion.insert(tagId: tagId, locale: 'en', label: en),
      );
  if (it != null) {
    await db
        .into(db.tagTranslations)
        .insert(
          TagTranslationsCompanion.insert(
            tagId: tagId,
            locale: 'it',
            label: it,
          ),
        );
  }
  await db
      .into(db.contentItemTags)
      .insert(
        ContentItemTagsCompanion.insert(contentId: contentId, tagId: tagId),
      );
}

Future<void> _publicContent(
  AppDatabase db,
  String id, {
  required String title,
  String summary = 'summary',
  String body = 'body',
  String category = 'composition',
  ContentType type = ContentType.tip,
  Difficulty difficulty = Difficulty.beginner,
  bool premium = false,
  EditorialStatus status = EditorialStatus.published,
  RightsStatus rights = RightsStatus.publishable,
  String license = 'CC-BY-4.0',
}) async {
  await db
      .into(db.contentItems)
      .insert(
        _item(
          id,
          titleKey: category,
          type: type,
          difficulty: difficulty,
          premium: premium,
          status: status,
        ),
      );
  await db
      .into(db.contentTranslations)
      .insert(
        _translation(
          'tr-$id-en',
          id,
          'en',
          title: title,
          summary: summary,
          body: body,
        ),
      );
  await _source(db, id, rights: rights, license: license);
}

Future<List<String>> _ids(
  DriftCatalogRepository repo, {
  String query = '',
  CatalogFilter filter = const CatalogFilter(),
  int limit = 20,
  int offset = 0,
  LocaleCode locale = const LocaleCode('en'),
}) async => (await repo.getPage(
  locale: locale,
  query: query,
  filter: filter,
  limit: limit,
  offset: offset,
)).items.map((item) => item.item.id).toList();

void main() {
  group('Step 5A SQLite catalog foundation', () {
    test('creates schema v5 with an operational FTS5 table', () async {
      final db = _db();
      expect(db.schemaVersion, 5);
      final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
      expect(fk.data['foreign_keys'], 1);
      final tables = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type='table' AND name='content_search'",
          )
          .get();
      expect(tables, hasLength(1));
      await _publicContent(db, 'fts', title: 'Clean schema title');
      expect(await _ids(DriftCatalogRepository(db), query: 'schema'), ['fts']);
      await db.close();
    });

    test(
      'migrates real v2 data, preserves rows, enables FK and backfills FTS',
      () async {
        final db = _v2Db();
        final repo = DriftCatalogRepository(db);
        expect((await db.select(db.userProfiles).get()).single.id, 'profile');
        expect((await db.select(db.contentItems).get()).single.id, 'legacy');
        expect(
          (await db.select(db.contentTranslations).get()).single.title,
          'Golden hour legacy',
        );
        expect(
          (await db.select(db.contentSources).get()).single.licenseType,
          'CC-BY-4.0',
        );
        expect((await db.select(db.tags).get()).single.code, 'golden-hour');
        expect(
          (await db.select(db.tagTranslations).get()).single.label,
          'Magic light',
        );
        expect(
          (await db.customSelect('PRAGMA foreign_keys').getSingle())
              .data['foreign_keys'],
          1,
        );
        expect(await _ids(repo, query: 'legacy'), ['legacy']);
        expect(await _ids(repo, query: 'Magic'), ['legacy']);
        await db.close();
      },
    );

    test(
      'searches title, summary, body, localized tags, case and diacritics',
      () async {
        final db = _db();
        final repo = DriftCatalogRepository(db);
        await _publicContent(db, 'title', title: 'Aperture ladder');
        await _publicContent(
          db,
          'summary',
          title: 'Neutral A',
          summary: 'Backlight silhouette recipe',
        );
        await _publicContent(
          db,
          'body',
          title: 'Neutral B',
          body: 'Use café shadows for depth',
        );
        await _publicContent(db, 'tagged', title: 'Neutral C');
        await _tag(
          db,
          'tagged',
          'street',
          en: 'Night reflections',
          it: 'Riflessi notturni',
        );
        expect(await _ids(repo, query: 'aperture'), ['title']);
        expect(await _ids(repo, query: 'silhouette'), ['summary']);
        expect(await _ids(repo, query: 'cafe'), ['body']);
        expect(
          await _ids(repo, query: 'RIFLESSI', locale: const LocaleCode('it')),
          ['tagged'],
        );
        expect(await _ids(repo, query: 'night'), ['tagged']);
        await db.close();
      },
    );

    test(
      'handles empty query, single and combined filters, and search plus filters',
      () async {
        final db = _db();
        final repo = DriftCatalogRepository(db);
        await _publicContent(
          db,
          'a',
          title: 'Portrait light',
          category: 'portrait',
          type: ContentType.guide,
          difficulty: Difficulty.advanced,
          premium: true,
        );
        await _tag(db, 'a', 'portrait', en: 'Portrait');
        await _publicContent(
          db,
          'b',
          title: 'Portrait basics',
          category: 'portrait',
        );
        expect(await _ids(repo), ['b', 'a']);
        expect(
          await _ids(
            repo,
            filter: const CatalogFilter(type: ContentType.guide),
          ),
          ['a'],
        );
        expect(
          await _ids(
            repo,
            filter: const CatalogFilter(
              category: 'portrait',
              difficulty: Difficulty.advanced,
              premium: true,
              tagCode: 'portrait',
            ),
          ),
          ['a'],
        );
        expect(
          await _ids(
            repo,
            query: 'portrait',
            filter: const CatalogFilter(premium: false),
          ),
          ['b'],
        );
        await db.close();
      },
    );

    test(
      'orders deterministically and paginates without duplicates, skips or false hasMore',
      () async {
        final db = _db();
        final repo = DriftCatalogRepository(db);
        for (final id in ['c', 'a', 'b', 'd', 'e']) {
          await _publicContent(
            db,
            id,
            title: 'Same rank $id',
            body: 'shared search term',
          );
        }
        final first = await repo.getPage(
          locale: const LocaleCode('en'),
          query: 'shared',
          limit: 2,
        );
        final second = await repo.getPage(
          locale: const LocaleCode('en'),
          query: 'shared',
          limit: 2,
          offset: 2,
        );
        final last = await repo.getPage(
          locale: const LocaleCode('en'),
          query: 'shared',
          limit: 2,
          offset: 4,
        );
        final all = [
          ...first.items,
          ...second.items,
          ...last.items,
        ].map((e) => e.item.id).toList();
        expect(all.toSet(), hasLength(5));
        expect(all, ['a', 'b', 'c', 'd', 'e']);
        expect(first.hasMore, isTrue);
        expect(second.hasMore, isTrue);
        expect(last.hasMore, isFalse);
        await db.close();
      },
    );

    test(
      'excludes non-public content and resolves locale fallback without mixing translations',
      () async {
        final db = _db();
        final repo = DriftCatalogRepository(db);
        await _publicContent(db, 'public', title: 'Public');
        await _publicContent(
          db,
          'draft',
          title: 'Draft',
          status: EditorialStatus.needsReview,
        );
        await _publicContent(
          db,
          'restricted',
          title: 'Restricted',
          rights: RightsStatus.restricted,
        );
        await _publicContent(
          db,
          'unlicensed',
          title: 'No license',
          license: '',
        );
        await db.into(db.contentItems).insert(_item('fallback'));
        await _source(db, 'fallback');
        await db
            .into(db.contentTranslations)
            .insert(
              _translation(
                'fallback-en',
                'fallback',
                'en',
                title: 'English title',
                summary: 'English summary',
                body: 'English body',
              ),
            );
        await db
            .into(db.contentTranslations)
            .insert(
              _translation(
                'fallback-pt',
                'fallback',
                'pt',
                title: 'Português',
                summary: 'Resumo',
                body: 'Corpo',
              ),
            );
        expect(await _ids(repo), ['fallback', 'public']);
        final resolved = (await repo.getPage(
          locale: const LocaleCode('pt-BR'),
        )).items.firstWhere((e) => e.item.id == 'fallback').translation;
        expect(resolved.locale.value, 'pt');
        expect(resolved.title, 'Português');
        await db
            .into(db.contentTranslations)
            .insert(
              _translation(
                'fallback-pt-br',
                'fallback',
                'pt-BR',
                title: 'Brasil',
                summary: 'Resumo BR',
                body: 'Corpo BR',
              ),
            );
        final exact = (await repo.getPage(
          locale: const LocaleCode('pt-BR'),
        )).items.firstWhere((e) => e.item.id == 'fallback').translation;
        expect(exact.locale.value, 'pt-BR');
        expect(exact.summary, 'Resumo BR');
        await db.close();
      },
    );

    test(
      'ranks only complete current published translations before fallback and pagination',
      () async {
        final db = _db();
        addTearDown(db.close);
        final repo = DriftCatalogRepository(db);
        const locale = LocaleCode('pt-BR');

        for (final id in ['review', 'blank-title', 'blank-body', 'exact']) {
          await _publicContent(
            db,
            id,
            title: 'Searchable English $id',
            body: 'English body $id',
          );
        }
        await db.into(db.contentTranslations).insert(
          _translation(
            'review-pt',
            'review',
            'pt',
            title: 'Searchable Portuguese base',
            body: 'Portuguese body',
          ),
        );
        await db.into(db.contentTranslations).insert(
          _translation(
            'review-pt-br',
            'review',
            'pt-BR',
            title: 'HiddenDraftTerm',
            status: TranslationStatus.needsReview,
          ),
        );
        await db.into(db.contentTranslations).insert(
          _translation(
            'blank-title-pt-br',
            'blank-title',
            'pt-BR',
            title: ' \u00a0\t',
          ),
        );
        await db.into(db.contentTranslations).insert(
          _translation(
            'blank-body-pt-br',
            'blank-body',
            'pt-BR',
            title: 'Preferred but incomplete',
            body: '\u2003\uFEFF ',
          ),
        );
        await db.into(db.contentTranslations).insert(
          _translation(
            'exact-pt-br',
            'exact',
            'pt-BR',
            title: 'Searchable exact locale',
            body: 'Exact body',
          ),
        );
        await db.into(db.contentItems).insert(_item('stale', version: 2));
        await _source(db, 'stale');
        await db.into(db.contentTranslations).insert(
          _translation(
            'stale-en',
            'stale',
            'en',
            title: 'Searchable current English',
            body: 'Current body',
            sourceVersion: 2,
          ),
        );
        await db.into(db.contentTranslations).insert(
          _translation(
            'stale-pt-br',
            'stale',
            'pt-BR',
            title: 'HiddenStaleTerm',
          ),
        );
        await db.into(db.contentItems).insert(_item('unavailable'));
        await _source(db, 'unavailable');
        await db.into(db.contentTranslations).insert(
          _translation(
            'unavailable-pt-br',
            'unavailable',
            'pt-BR',
            title: 'Searchable incomplete only',
            body: '',
          ),
        );

        final expectedLocales = {
          'review': 'pt',
          'blank-title': 'en',
          'blank-body': 'en',
          'stale': 'en',
          'exact': 'pt-BR',
        };
        final unfiltered = await repo.getPage(locale: locale, limit: 10);
        expect(unfiltered.items, hasLength(expectedLocales.length));
        expect(
          {
            for (final item in unfiltered.items)
              item.item.id: item.translation.locale.value,
          },
          expectedLocales,
        );
        final detailed = <String, String>{};
        for (final item in unfiltered.items) {
          expect(item.translation.isPublishable, isTrue);
          final detail = await repo.getPublishedDetailById(
            item.item.id,
            locale: locale,
          );
          expect(detail, isNotNull);
          expect(detail!.content.translation.id, item.translation.id);
          expect(detail.content.translation.title, item.translation.title);
          expect(detail.content.translation.body, item.translation.body);
          detailed[item.item.id] = detail.content.translation.locale.value;
        }
        expect(detailed, expectedLocales);
        expect(
          await repo.getPublishedDetailById('unavailable', locale: locale),
          isNull,
        );

        final pages = <CatalogPage>[
          await repo.getPage(locale: locale, query: 'searchable', limit: 2),
          await repo.getPage(
            locale: locale,
            query: 'searchable',
            limit: 2,
            offset: 2,
          ),
          await repo.getPage(
            locale: locale,
            query: 'searchable',
            limit: 2,
            offset: 4,
          ),
        ];
        expect(pages.map((page) => page.items.length), [2, 2, 1]);
        expect(pages.map((page) => page.hasMore), [true, true, false]);
        final searchItems = pages.expand((page) => page.items).toList();
        expect(searchItems.map((item) => item.item.id).toSet().length, 5);
        expect(
          {
            for (final item in searchItems)
              item.item.id: item.translation.locale.value,
          },
          expectedLocales,
        );
        expect(await _ids(repo, query: 'HiddenDraftTerm', locale: locale), isEmpty);
        expect(await _ids(repo, query: 'HiddenStaleTerm', locale: locale), isEmpty);
        // An incomplete preferred translation cannot provide search terms for
        // a result whose visible language falls back to English.
        expect(await _ids(repo, query: 'incomplete', locale: locale), isEmpty);
        // Test a unique body term from a translation with a blank title.
        await (db.update(db.contentTranslations)..where(
          (t) => t.id.equals('blank-title-pt-br'),
        )).write(const ContentTranslationsCompanion(
          body: Value('GhostBodyOnlyTerm'),
        ));
        expect(await _ids(repo, query: 'GhostBodyOnlyTerm', locale: locale), isEmpty);
        await (db.update(db.contentTranslations)..where(
          (t) => t.id.equals('blank-body-pt-br'),
        )).write(const ContentTranslationsCompanion(
          body: Value('Complete Portuguese body'),
        ));
        expect(await _ids(repo, query: 'incomplete', locale: locale), ['blank-body']);
        // Restore the incomplete state and force both tag-trigger variants
        // (item tag/link and tag-label update) to rebuild its FTS row.
        await (db.update(db.contentTranslations)..where(
          (t) => t.id.equals('blank-body-pt-br'),
        )).write(const ContentTranslationsCompanion(
          body: Value('\u2003\uFEFF '),
        ));
        await _tag(db, 'blank-body', 'intersection', en: 'TagVisibleTerm');
        await (db.update(db.tagTranslations)..where(
          (t) => t.tagId.equals('tag-intersection'),
        )).write(const TagTranslationsCompanion(label: Value('TagChangedTerm')));
        expect(await _ids(repo, query: 'incomplete', locale: locale), isEmpty);
        expect(await _ids(repo, query: 'TagChangedTerm', locale: locale), ['blank-body']);

      },
    );


    test('reopens legacy v5 FTS definitions once without touching saved data', () async {
      final work = await Directory.systemTemp.createTemp('framelab-fts-v5-');
      addTearDown(() async { await work.delete(recursive: true); });
      final file = File('${work.path}/catalog.sqlite');
      final old = AppDatabase(NativeDatabase(file));
      try {
        await _publicContent(old, 'fallback', title: 'Visible English title');
        await old.into(old.contentTranslations).insert(
          _translation(
            'fallback-pt-br', 'fallback', 'pt-BR',
            title: 'LegacyGhostTerm', body: '\uFEFF\u2003',
          ),
        );
        await old.into(old.savedItems).insert(SavedItemsCompanion.insert(
          id: 'preserved-save', contentId: 'fallback',
          note: const Value('synthetic personal note'), status: 'tried',
          savedAtUtcMs: 1, updatedAtUtcMs: 2,
        ));
        // Install the previous v5 trigger body on a real persisted database:
        // it included published/current translations even when incomplete.
        await old.customStatement('DROP TRIGGER content_search_translations_au');
        await old.customStatement("""
          CREATE TRIGGER content_search_translations_au AFTER UPDATE ON content_translations BEGIN
          DELETE FROM content_search WHERE content_id = NEW.content_id;
          INSERT INTO content_search
          SELECT c.id, group_concat(t.title, ' '), group_concat(t.summary, ' '),
          group_concat(t.body, ' '),
          coalesce((SELECT group_concat(tt.label, ' ') FROM content_item_tags x
          JOIN tag_translations tt ON tt.tag_id = x.tag_id WHERE x.content_id = c.id), ''),
          coalesce((SELECT group_concat(g.code, ' ') FROM content_item_tags x
          JOIN tags g ON g.id = x.tag_id WHERE x.content_id = c.id), '')
          FROM content_items c LEFT JOIN content_translations t
          ON t.content_id = c.id AND t.translation_status = 'published'
          AND t.source_version = c.version
          WHERE c.id = NEW.content_id GROUP BY c.id; END
          """);
        await old.customStatement(
          "UPDATE content_translations SET title = 'LegacyGhostTerm' WHERE id = 'fallback-pt-br'",
        );
        final legacy = DriftCatalogRepository(old);
        expect(await _ids(legacy, query: 'LegacyGhostTerm', locale: const LocaleCode('pt-BR')), ['fallback']);
      } finally {
        await old.close();
      }

      final repaired = AppDatabase(NativeDatabase(file));
      late int schemaCookie;
      try {
        final catalog = DriftCatalogRepository(repaired);
        expect(repaired.schemaVersion, 5);
        expect(await _ids(catalog, query: 'LegacyGhostTerm', locale: const LocaleCode('pt-BR')), isEmpty);
        expect(await _ids(catalog, query: 'Visible', locale: const LocaleCode('pt-BR')), ['fallback']);
        expect((await repaired.select(repaired.contentTranslations).get()).length, 2);
        expect((await repaired.select(repaired.contentSources).getSingle()).rightsStatus, 'publishable');
        expect((await repaired.select(repaired.savedItems).getSingle()).note, 'synthetic personal note');
        schemaCookie = (await repaired.customSelect('PRAGMA schema_version').getSingle()).read<int>('schema_version');
      } finally {
        await repaired.close();
      }

      final current = AppDatabase(NativeDatabase(file));
      try {
        expect((await current.customSelect('PRAGMA schema_version').getSingle()).read<int>('schema_version'), schemaCookie,
          reason: 'Correct definitions must not be dropped/recreated on every open');
        final catalog = DriftCatalogRepository(current);
        expect(await _ids(catalog, query: 'LegacyGhostTerm'), isEmpty);

        // A different trigger can retain the entire eligibility predicate
        // while producing incorrect rows. Reproduce this on the same file.
        final trigger = (await current.customSelect(
          "SELECT sql FROM sqlite_master WHERE name = 'content_search_translations_au'",
        ).getSingle()).read<String>('sql');
        final drifted = trigger.replaceFirst(
          'WHERE c.id = NEW.content_id',
          "WHERE c.id = 'not-a-real-content-id'",
        );
        expect(drifted, isNot(trigger));
        await current.customStatement('DROP TRIGGER content_search_translations_au');
        await current.customStatement(drifted);
        await current.customStatement(
          "UPDATE content_translations SET title = 'RepairedVisibleTerm' WHERE id = 'tr-fallback-en'",
        );
        expect(await _ids(catalog, query: 'RepairedVisibleTerm'), isEmpty);
      } finally {
        await current.close();
      }

      final repairedDrift = AppDatabase(NativeDatabase(file));
      try {
        expect(repairedDrift.schemaVersion, 5);
        final catalog = DriftCatalogRepository(repairedDrift);
        expect(await _ids(catalog, query: 'RepairedVisibleTerm'), ['fallback']);
        expect(await _ids(catalog, query: 'LegacyGhostTerm'), isEmpty);
        expect((await repairedDrift.select(repairedDrift.savedItems).getSingle()).note,
          'synthetic personal note');
        expect((await repairedDrift.select(repairedDrift.contentTranslations).get()).length, 2);
      } finally {
        await repairedDrift.close();
      }
    });

    test(
      'returns complete publishable detail and hides missing or non-public detail',
      () async {
        final db = _db();
        final repo = DriftCatalogRepository(db);
        await _publicContent(db, 'detail', title: 'Detail title');
        await _tag(
          db,
          'detail',
          'detail-tag',
          en: 'Detail tag',
          it: 'Etichetta dettaglio',
        );
        await _publicContent(
          db,
          'hidden',
          title: 'Hidden',
          status: EditorialStatus.needsReview,
        );
        final detail = await repo.getPublishedDetailById(
          'detail',
          locale: const LocaleCode('it'),
        );
        expect(detail, isNotNull);
        expect(detail!.content.item.id, 'detail');
        expect(detail.tags.single.label, 'Etichetta dettaglio');
        expect(detail.sources.single.licenseType, 'CC-BY-4.0');
        expect(detail.sources.single.attributionText, 'Attribution');
        expect(
          await repo.getPublishedDetailById(
            'missing',
            locale: const LocaleCode('en'),
          ),
          isNull,
        );
        expect(
          await repo.getPublishedDetailById(
            'hidden',
            locale: const LocaleCode('en'),
          ),
          isNull,
        );
        await db.close();
      },
    );

    test('excludes whitespace-only source licenses from list, search and detail', () async {
      final db = _db();
      addTearDown(db.close);
      final repo = DriftCatalogRepository(db);
      const locale = LocaleCode('en');
      const blank = '\t\u2003\uFEFF\u00A0';
      expect(blank.trim(), isEmpty);
      await _publicContent(db, 'blank', title: 'Matching alpha', license: blank);
      await _publicContent(db, 'mixed', title: 'Matching bravo');
      await _source(db, 'mixed', sourceId: 'mixed-blank-source', license: blank);
      await _source(db, 'mixed', sourceId: 'mixed-restricted-source', rights: RightsStatus.restricted);
      await _publicContent(db, 'valid', title: 'Matching charlie');
      expect(await _ids(repo), ['mixed', 'valid']);
      expect((await _ids(repo, query: 'Matching')).toSet(), {'mixed', 'valid'});
      final page = await repo.getPage(locale: locale, limit: 1);
      expect(page.items.single.item.id, 'mixed');
      expect(page.hasMore, isTrue);
      expect(await repo.getPublishedById('blank', locale: locale), isNull);
      expect(await repo.getPublishedDetailById('blank', locale: locale), isNull);
      final mixed = await repo.getPublishedDetailById('mixed', locale: locale);
      expect(mixed, isNotNull);
      expect(mixed!.sources.map((s) => s.id), ['source-mixed']);
      await (db.update(db.contentSources)..where((s) => s.id.equals('source-mixed'))).write(const ContentSourcesCompanion(licenseType: Value(blank)));
      expect(await _ids(repo), ['valid']);
      expect(await repo.getPublishedDetailById('mixed', locale: locale), isNull);
    });

    test('catalog page and detail hydrate inside one read transaction each', () async {
      final trace = _ReadSnapshotTrace();
      final db = AppDatabase(NativeDatabase.memory().interceptWith(trace));
      addTearDown(db.close);
      final repo = DriftCatalogRepository(db);
      const locale = LocaleCode('en');
      await _publicContent(db, 'sync', title: 'Snapshot title');
      await _tag(db, 'sync', 'snapshot-tag');

      void expectOneSnapshot() {
        // Trace the real Drift executor, not a fake repository. Eligibility,
        // rows, tags and attribution cannot be split across executors.
        expect(trace.reads.length, greaterThan(1));
        final first = trace.reads.first;
        expect(first, isA<TransactionExecutor>());
        expect(trace.reads.every((executor) => identical(executor, first)), isTrue);
      }

      trace.reads.clear();
      expect((await repo.getPage(locale: locale)).items.single.item.id, 'sync');
      expectOneSnapshot();

      trace.reads.clear();
      final detail = await repo.getPublishedDetailById('sync', locale: locale);
      expect(detail!.sources.single.id, 'source-sync');
      expectOneSnapshot();
    });

    test('watchPublished invalidates on source, translation and tag-only changes', () async {
      final db = _db();
      addTearDown(db.close);
      final repo = DriftCatalogRepository(db);
      const locale = LocaleCode('en');
      await _publicContent(db, 'sync', title: 'Original title');
      await _tag(db, 'sync', 'initial-tag');

      final updates = StreamIterator(repo.watchPublished(locale: locale));
      addTearDown(updates.cancel);
      Future<List<LocalizedContent>> nextUpdate() async {
        expect(await updates.moveNext().timeout(const Duration(seconds: 5)), isTrue);
        return updates.current;
      }

      expect((await nextUpdate()).single.translation.title, 'Original title');
      await (db.update(db.contentTranslations)
            ..where((row) => row.id.equals('tr-sync-en')))
          .write(const ContentTranslationsCompanion(title: Value('Revised title')));
      expect((await nextUpdate()).single.translation.title, 'Revised title');

      await (db.update(db.tags)..where((row) => row.id.equals('tag-initial-tag')))
          .write(const TagsCompanion(code: Value('revised-tag')));
      expect((await nextUpdate()).single.tags.single.code, 'revised-tag');

      // Revoking only the source must remove the item without touching
      // content_items, then restoring publishing rights re-admits it.
      await (db.update(db.contentSources)
            ..where((row) => row.id.equals('source-sync')))
          .write(ContentSourcesCompanion(rightsStatus: Value(RightsStatus.restricted.name)));
      expect(await nextUpdate(), isEmpty);
      expect(await repo.getPublishedDetailById('sync', locale: locale), isNull);

      await (db.update(db.contentSources)
            ..where((row) => row.id.equals('source-sync')))
          .write(ContentSourcesCompanion(rightsStatus: Value(RightsStatus.publishable.name)));
      expect((await nextUpdate()).single.item.id, 'sync');

      await (db.delete(db.contentItemSources)
            ..where((row) => row.contentId.equals('sync')))
          .go();
      expect(await nextUpdate(), isEmpty);
      await updates.cancel();
    });

    test('keeps FTS synchronized after translation and tag changes', () async {
      final db = _db();
      final repo = DriftCatalogRepository(db);
      await _publicContent(
        db,
        'sync',
        title: 'Original title',
        body: 'Original body',
      );
      expect(await _ids(repo, query: 'replacement'), isEmpty);
      await (db.update(
        db.contentTranslations,
      )..where((t) => t.id.equals('tr-sync-en'))).write(
        const ContentTranslationsCompanion(
          title: Value('Replacement title'),
          body: Value('Updated searchable body'),
        ),
      );
      expect(await _ids(repo, query: 'replacement'), ['sync']);
      await _tag(db, 'sync', 'sync-tag', en: 'Fresh tag');
      expect(await _ids(repo, query: 'fresh'), ['sync']);
      await (db.update(db.tagTranslations)..where(
            (t) => t.tagId.equals('tag-sync-tag') & t.locale.equals('en'),
          ))
          .write(const TagTranslationsCompanion(label: Value('Renamed tag')));
      expect(await _ids(repo, query: 'renamed'), ['sync']);
      await (db.delete(db.tagTranslations)..where(
            (t) => t.tagId.equals('tag-sync-tag') & t.locale.equals('en'),
          ))
          .go();
      expect(await _ids(repo, query: 'renamed'), isEmpty);
      await (db.delete(db.contentItemTags)..where(
            (t) => t.contentId.equals('sync') & t.tagId.equals('tag-sync-tag'),
          ))
          .go();
      await (db.update(db.tags)..where((t) => t.id.equals('tag-sync-tag')))
          .write(const TagsCompanion(code: Value('after-removal')));
      expect(await _ids(repo, query: 'after-removal'), isEmpty);
      await db.close();
    });
  });
}
