import 'package:drift/drift.dart';
import 'package:flutter/services.dart';

import '../../../core/database/app_database.dart';
import '../domain/editorial_package.dart';
import 'editorial_importer.dart';

const bundledCatalogPackageAsset = 'editorial/catalog/package.json';
const bundledCatalogAssetRoot = 'editorial/catalog/';
const bundledCatalogPackageId = 'framelab-bundled-catalog';
const bundledCatalogPackageVersion = 5;

// Small structural identity for the versioned bundle. Update with any package
// content/version/locale change; the package identity test prevents drift.
// Reading this on the hot path avoids opening, parsing or validating the full
// editorial JSON and assets on every startup.
const _bundleVersions = <String, int>{
  'seed-exposure-triangle-basics': 3,
  'seed-golden-hour-portraits': 3,
  'seed-leading-lines-composition': 3,
  'seed-low-light-stability': 3,
  'seed-white-balance-color': 3,
  'seed-background-separation': 3,
  'seed-histogram-check': 3,
  'seed-rule-of-thirds-practice': 3,
  'seed-motion-shutter-speed': 3,
  'seed-lens-cleaning-checklist': 3,
  'editorial-focus-single-point': 3,
  'editorial-focal-length-distance': 3,
  'editorial-backlight-metering': 3,
  'editorial-blue-hour-balance': 3,
  'editorial-macro-plane-focus': 3,
  'editorial-night-highlight-check': 3,
  'editorial-black-white-tones': 3,
  'editorial-color-palette-limit': 3,
  'editorial-visual-story-sequence': 3,
  'editorial-nondestructive-edit': 3,
  'editorial-iso-shadow-test': 3,
  'editorial-aperture-depth-map': 3,
  'editorial-shutter-motion-ladder': 3,
  'editorial-urban-layer-hunt': 3,
  'editorial-landscape-edge-scan': 3,
  'editorial-portrait-background-check': 3,
  'editorial-perspective-one-subject': 3,
  'editorial-observation-contact-sheet': 3,
  'editorial-preflight-camera-check': 3,
  'editorial-selection-pair-compare': 3,
  'editorial-draft-reflection-study': 1,
  'editorial-exposure-read-histogram-highlights': 1,
  'editorial-exposure-compensate-backlight': 1,
  'editorial-exposure-protect-important-highlights': 1,
  'editorial-exposure-bracket-static-contrast': 1,
  'editorial-exposure-spot-meter-reference-tone': 1,
  'editorial-exposure-ettr-without-clipping': 1,
  'editorial-exposure-lock-repeatable-comparison': 2,
  'editorial-exposure-manual-panorama-consistency': 2,
};
const _allBundleLocales = <String>{'en', 'it', 'es', 'fr', 'de', 'pt', 'pt-BR'};

Set<String> _expectedLocales(String id) =>
    id == 'editorial-draft-reflection-study'
        ? const {'en'}
        : _allBundleLocales;

bool bundledCatalogIdentityMatches(EditorialPackage package) {
  final seen = <String>{};
  for (final entry in package.list('contents')) {
    final content = objectAt(entry);
    final id = content?['id'];
    if (content == null ||
        id is! String ||
        !seen.add(id) ||
        !_bundleVersions.containsKey(id) ||
        content['version'] != _bundleVersions[id]) {
      return false;
    }
    final translations = content['translations'];
    if (translations is! List) return false;
    final expectedLocales = _expectedLocales(id);
    final locales = <String>{};
    for (final entry in translations) {
      final translation = objectAt(entry);
      final locale = translation?['locale'];
      if (translation == null ||
          locale is! String ||
          !expectedLocales.contains(locale) ||
          !locales.add(locale) ||
          translation['sourceVersion'] != _bundleVersions[id]) {
        return false;
      }
    }
    if (locales.length != expectedLocales.length) return false;
  }
  return seen.length == _bundleVersions.length;
}

typedef BundledTextLoader = Future<String> Function(String key);
typedef BundledBytesLoader = Future<List<int>> Function(String key);

class BundledCatalogBootstrap {
  BundledCatalogBootstrap(
    this.database, {
    BundledTextLoader? textLoader,
    BundledBytesLoader? bytesLoader,
    bool? useInstallCache,
  }) : _textLoader =
           textLoader ?? ((key) => rootBundle.loadString(key, cache: false)),
       _bytesLoader = bytesLoader ?? _rootBundleBytes,
       _useInstallCache =
           useInstallCache ?? (textLoader == null && bytesLoader == null);

  final AppDatabase database;
  final BundledTextLoader _textLoader;
  final BundledBytesLoader _bytesLoader;
  final bool _useInstallCache;

  Future<EditorialImportResult> install() async {
    int? installedPackageVersion;
    if (_useInstallCache) {
      final cached = await database.transaction(() async {
        final marker = await database
            .customSelect(
              '''
              SELECT package_version, content_count
              FROM bundled_catalog_installations
              WHERE package_id = ?
              ''',
              variables: [Variable.withString(bundledCatalogPackageId)],
            )
            .getSingleOrNull();
        if (marker == null) return false;
        installedPackageVersion = marker.read<int>('package_version');
        return installedPackageVersion == bundledCatalogPackageVersion &&
            marker.read<int>('content_count') == _bundleVersions.length &&
            await _bundleIsStructurallyIntact();
      });
      if (cached) {
        return EditorialImportResult(
          inserted: 0,
          updated: 0,
          unchanged: _bundleVersions.length,
        );
      }
      if (installedPackageVersion != null &&
          installedPackageVersion! > bundledCatalogPackageVersion) {
        throw StateError('Cannot downgrade the installed bundled catalog.');
      }
    }

    final source = await _textLoader(bundledCatalogPackageAsset);
    final package = EditorialPackage.fromJson(
      source,
      assetLoader: (relativePath) =>
          _bytesLoader('$bundledCatalogAssetRoot$relativePath'),
    );

    if (package.id != bundledCatalogPackageId ||
        package.version != bundledCatalogPackageVersion) {
      throw StateError(
        'Bundled catalog metadata does not match the application constants.',
      );
    }

    if (_useInstallCache && !bundledCatalogIdentityMatches(package)) {
      throw StateError('Bundled catalog structural identity does not match.');
    }

    // A restore can retain the package marker while missing rows in catalog
    // tables. Validate and repair from the trusted bundle, atomically with the
    // post-repair integrity check and cache marker update. Normal newer-bundle
    // upgrades keep the importer's existing metadata update semantics.
    return EditorialImporter(database).import(
      package,
      repairMissingSameVersion: true,
      preserveExistingMetadata:
          _useInstallCache &&
          (installedPackageVersion == null ||
              installedPackageVersion == bundledCatalogPackageVersion),
      beforeCommit: _useInstallCache ? () async {
        final marker = await database.customSelect(
          'SELECT package_version FROM bundled_catalog_installations '
          'WHERE package_id = ?',
          variables: [Variable.withString(bundledCatalogPackageId)],
        ).getSingleOrNull();
        if (marker != null &&
            marker.read<int>('package_version') > bundledCatalogPackageVersion) {
          throw StateError('Cannot downgrade the installed bundled catalog.');
        }
        if (!await _bundleIsStructurallyIntact()) {
          throw StateError('Bundled catalog is incomplete after safe repair.');
        }
        await database.customStatement(
          '''
          INSERT INTO bundled_catalog_installations(
            package_id, package_version, content_count, installed_at_utc_ms
          ) VALUES (?, ?, ?, ?)
          ON CONFLICT(package_id) DO UPDATE SET
            package_version = excluded.package_version,
            content_count = excluded.content_count,
            installed_at_utc_ms = excluded.installed_at_utc_ms
          ''',
          [
            package.id,
            package.version,
            package.list('contents').length,
            DateTime.now().toUtc().millisecondsSinceEpoch,
          ],
        );
      } : null,
    );
  }

  /// Validate identities, current translation versions and one FTS row per
  /// bundled item. The queries intentionally do not fetch editorial bodies.
  /// A newer installed item is outside the authority of this older bundle.
  Future<bool> _bundleIsStructurallyIntact() async {
    final items = await database
        .customSelect('SELECT id, version FROM content_items')
        .get();
    final versions = {
      for (final row in items) row.read<String>('id'): row.read<int>('version'),
    };
    final translations = await database.customSelect(
      'SELECT content_id, locale, source_version FROM content_translations',
    ).get();
    final translationVersions = <String, Map<String, int>>{};
    for (final row in translations) {
      (translationVersions[row.read<String>('content_id')] ??= {})[
        row.read<String>('locale')
      ] = row.read<int>('source_version');
    }
    final ftsRows = await database.customSelect(
      'SELECT content_id, COUNT(*) AS n FROM content_search GROUP BY content_id',
    ).get();
    final ftsCounts = {
      for (final row in ftsRows)
        row.read<String>('content_id'): row.read<int>('n'),
    };
    for (final entry in _bundleVersions.entries) {
      final installed = versions[entry.key];
      if (installed == null || installed < entry.value) return false;
      if (installed > entry.value) continue;
      final locales = translationVersions[entry.key];
      if (locales == null ||
          _expectedLocales(entry.key)
              .any((locale) => locales[locale] != entry.value) ||
          ftsCounts[entry.key] != 1) {
        return false;
      }
    }
    return true;
  }

  static Future<List<int>> _rootBundleBytes(String key) async {
    final ByteData data = await rootBundle.load(key);
    return data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
  }
}
