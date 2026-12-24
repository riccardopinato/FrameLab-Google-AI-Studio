import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/editorial_package.dart';
import '../domain/editorial_validation.dart';

class EditorialImportException implements Exception {
  const EditorialImportException(this.report);
  final EditorialReport report;
  @override
  String toString() => report.render();
}

class EditorialImportResult {
  const EditorialImportResult({
    required this.inserted,
    required this.updated,
    required this.unchanged,
  });
  final int inserted;
  final int updated;
  final int unchanged;
}

/// Validates first, then applies only catalog tables in one Drift transaction.
/// Personal tables are never deleted or rewritten.
class EditorialImporter {
  EditorialImporter(this.database, {EditorialValidator? validator})
    : validator = validator ?? EditorialValidator();
  final AppDatabase database;
  final EditorialValidator validator;

  Future<EditorialImportResult> import(
    EditorialPackage package, {
    bool repairMissingSameVersion = false,
    bool preserveExistingMetadata = false,
    Future<void> Function()? beforeCommit,
  }) async {
    final report = await validator.validate(package);
    if (!report.isValid) throw EditorialImportException(report);
    final contents = package
        .list('contents')
        .map(objectAt)
        .whereType<Map<String, Object?>>()
        .toList();
    // The version snapshot and catalog mutations share the transaction so a
    // concurrent importer cannot invalidate the downgrade check.
    return database.transaction(() async {
      final installedRows = contents.isEmpty
          ? const <ContentItem>[]
          : await (database.select(database.contentItems)..where(
                  (row) => row.id.isIn(
                    contents.map((content) => content['id']! as String),
                  ),
                ))
                .get();
      final installedById = {for (final row in installedRows) row.id: row};
      final versionIssues = <EditorialIssue>[];
      var inserted = 0, updated = 0, unchanged = 0;
      for (var i = 0; i < contents.length; i++) {
        final row = installedById[contents[i]['id']! as String];
        if (row == null) {
          inserted++;
          continue;
        }
        final incoming = contents[i]['version']! as int;
        if (incoming < row.version) {
          versionIssues.add(
            EditorialIssue(
              EditorialSeverity.error,
              'content.downgrade',
              '\$.contents[$i].version',
              'Incoming version $incoming is older than installed version ${row.version}.',
              'Increase the version or remove this content from the package.',
            ),
          );
        } else if (incoming == row.version) {
          unchanged++;
        } else {
          updated++;
        }
      }
      if (versionIssues.isNotEmpty) {
        throw EditorialImportException(
          EditorialReport(
            packageId: package.id,
            counts: report.counts,
            issues: [...report.issues, ...versionIssues],
          ),
        );
      }
      final now = DateTime.parse(
        package.string('generatedAt'),
      ).toUtc().millisecondsSinceEpoch;
      for (final source
          in package
              .list('sources')
              .map(objectAt)
              .whereType<Map<String, Object?>>()) {
        final sourceRow = ContentSourcesCompanion.insert(
          id: source['id']! as String,
          title: source['title']! as String,
          author: Value(source['author'] as String?),
          publisher: Value(source['publisher'] as String?),
          publicationYear: Value(source['publicationYear'] as int?),
          sourceUri: Value(source['url'] as String?),
          originalLocale: source['originalLocale']! as String,
          licenseType: source['licenseType']! as String,
          licenseReference: Value(source['licenseUrl'] as String?),
          attributionText: Value(source['attributionText'] as String?),
          rightsStatus: source['rightsStatus']! as String,
          createdAtUtcMs: now,
          updatedAtUtcMs: now,
        );
        final sources = database.into(database.contentSources);
        if (preserveExistingMetadata) {
          await sources.insert(sourceRow, mode: InsertMode.insertOrIgnore);
        } else {
          await sources.insertOnConflictUpdate(sourceRow);
        }
      }
      for (final tag
          in package
              .list('tags')
              .map(objectAt)
              .whereType<Map<String, Object?>>()) {
        final tagRow = TagsCompanion.insert(
          id: tag['id']! as String,
          code: tag['code']! as String,
        );
        final tags = database.into(database.tags);
        if (preserveExistingMetadata) {
          await tags.insert(tagRow, mode: InsertMode.insertOrIgnore);
        } else {
          await tags.insertOnConflictUpdate(tagRow);
        }
        final labels = objectAt(tag['labels']) ?? const <String, Object?>{};
        for (final entry in labels.entries) {
          final label = TagTranslationsCompanion.insert(
            tagId: tag['id']! as String,
            locale: entry.key,
            label: entry.value! as String,
          );
          final labelsTable = database.into(database.tagTranslations);
          if (preserveExistingMetadata) {
            await labelsTable.insert(label, mode: InsertMode.insertOrIgnore);
          } else {
            await labelsTable.insertOnConflictUpdate(label);
          }
        }
      }
      for (final content in contents) {
        final id = content['id']! as String;
        final existing = installedById[id];
        final version = content['version']! as int;
        if (existing != null && existing.version == version) {
          if (repairMissingSameVersion) {
            final translationsRepaired = await _installTranslations(
              content,
              now,
              repairOnly: true,
            );
            final indexRepaired = await _repairMissingSearchRow(id);
            if (translationsRepaired || indexRepaired) {
              unchanged--;
              updated++;
            }
          }
          continue;
        }
        await database
            .into(database.contentItems)
            .insertOnConflictUpdate(
              ContentItemsCompanion.insert(
                id: id,
                type: content['type']! as String,
                primaryCategory: content['category']! as String,
                difficulty: content['difficulty']! as String,
                premium: content['premium'] as bool? ?? false,
                canonicalLocale: content['canonicalLocale']! as String,
                editorialStatus: content['editorialStatus']! as String,
                version: version,
                createdAtUtcMs: existing?.createdAtUtcMs ?? now,
                updatedAtUtcMs: now,
                publishedAtUtcMs: Value(
                  content['editorialStatus'] == 'published' ? now : null,
                ),
              ),
            );
        if (existing != null && version > existing.version) {
          await (database.update(
            database.contentTranslations,
          )..where((row) => row.contentId.equals(id))).write(
            ContentTranslationsCompanion(
              translationStatus: const Value('outdated'),
              updatedAtUtcMs: Value(now),
            ),
          );
        }
        await (database.delete(
          database.contentItemSources,
        )..where((t) => t.contentId.equals(id))).go();
        for (final sourceId
            in (content['sourceIds']! as List).whereType<String>()) {
          await database
              .into(database.contentItemSources)
              .insert(
                ContentItemSourcesCompanion.insert(
                  contentId: id,
                  sourceId: sourceId,
                ),
              );
        }
        await (database.delete(
          database.contentItemTags,
        )..where((t) => t.contentId.equals(id))).go();
        for (final tagId in (content['tags']! as List).whereType<String>()) {
          await database
              .into(database.contentItemTags)
              .insert(
                ContentItemTagsCompanion.insert(contentId: id, tagId: tagId),
              );
        }
        await _installTranslations(content, now);
      }
      await beforeCommit?.call();
      return EditorialImportResult(
        inserted: inserted,
        updated: updated,
        unchanged: unchanged,
      );
    });
  }

  Future<bool> _installTranslations(
    Map<String, Object?> content,
    int now, {
    bool repairOnly = false,
  }) async {
    final id = content['id']! as String;
    final version = content['version']! as int;
    var changed = false;
    for (final translation
        in (content['translations']! as List)
            .map(objectAt)
            .whereType<Map<String, Object?>>()) {
      final locale = translation['locale']! as String;
      final old =
          await (database.select(database.contentTranslations)..where(
                (t) => t.contentId.equals(id) & t.locale.equals(locale),
              ))
              .getSingleOrNull();
      if (repairOnly && old != null) {
        // Never overwrite an existing current-version translation or a
        // review/rights restriction. A prior-version row marked outdated is
        // only repairable from this already validated current-version package.
        if (old.sourceVersion >= version ||
            old.translationStatus != 'outdated') {
          continue;
        }
      }
      await database
          .into(database.contentTranslations)
          .insertOnConflictUpdate(
            ContentTranslationsCompanion.insert(
              id: old?.id ?? '$id-$locale',
              contentId: id,
              locale: locale,
              title: translation['title']! as String,
              summary: translation['summary']! as String,
              body: translation['body']! as String,
              translationStatus: translation['status']! as String,
              translationMethod: translation['method']! as String,
              sourceVersion: translation['sourceVersion']! as int,
              reviewedAtUtcMs: Value(
                translation['reviewedAt'] == null
                    ? null
                    : DateTime.parse(
                        translation['reviewedAt']! as String,
                      ).toUtc().millisecondsSinceEpoch,
              ),
              createdAtUtcMs: old?.createdAtUtcMs ?? now,
              updatedAtUtcMs: now,
            ),
          );
      changed = true;
    }
    return changed;
  }

  // Repair a missing or duplicate derived index row by invoking the existing
  // translation trigger, without changing any translation or personal value.
  Future<bool> _repairMissingSearchRow(String id) async {
    Future<int> indexCount() async =>
        (await database.customSelect(
          'SELECT COUNT(*) AS n FROM content_search WHERE content_id = ?',
          variables: [Variable.withString(id)],
        ).getSingle()).read<int>('n');
    if (await indexCount() == 1) return false;
    await database.customStatement(
      'UPDATE content_translations SET updated_at_utc_ms = updated_at_utc_ms '
      'WHERE id = (SELECT id FROM content_translations WHERE content_id = ? '
      'ORDER BY id LIMIT 1)',
      [id],
    );
    if (await indexCount() != 1) {
      throw StateError('Cannot repair the bundled search row for $id.');
    }
    return true;
  }
}
