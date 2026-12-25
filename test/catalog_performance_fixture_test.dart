// Test-only consumer of Factory GOLDEN_PERFORMANCE_REGRESSION_FIXTURES_v1.
// Measurement contract adapted for async SQLite from
// reference_engines/lib/src/performance_fixtures.dart @
// be73f82f3006687340b6078e18035722b0e968c4 (Core #52).
// Same FNV-1a code-unit digest and ceil percentile; no geo generator copied.
// No latency threshold or device / Store certification.
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/core/database/app_database.dart';
import 'package:framelab/features/catalog/data/drift_catalog_repository.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';
import 'package:framelab/features/editorial/data/bundled_catalog_bootstrap.dart';

const _expectedPublishedIds = <String>[
  'editorial-macro-plane-focus',
  'editorial-blue-hour-balance',
  'seed-exposure-triangle-basics',
  'editorial-exposure-bracket-static-contrast',
  'seed-motion-shutter-speed',
  'editorial-observation-contact-sheet',
  'editorial-portrait-background-check',
  'seed-histogram-check',
  'editorial-focus-single-point',
  'seed-lens-cleaning-checklist',
  'editorial-focal-length-distance',
  'editorial-exposure-compensate-backlight',
  'editorial-black-white-tones',
  'editorial-exposure-protect-important-highlights',
  'editorial-nondestructive-edit',
  'editorial-exposure-ettr-without-clipping',
  'editorial-urban-layer-hunt',
  'editorial-iso-shadow-test',
  'editorial-exposure-manual-panorama-consistency',
  'editorial-color-palette-limit',
  'editorial-exposure-lock-repeatable-comparison',
  'editorial-aperture-depth-map',
  'editorial-backlight-metering',
  'editorial-perspective-one-subject',
  'seed-rule-of-thirds-practice',
  'editorial-shutter-motion-ladder',
  'editorial-night-highlight-check',
  'editorial-exposure-read-histogram-highlights',
  'editorial-preflight-camera-check',
  'editorial-landscape-edge-scan',
  'editorial-selection-pair-compare',
  'seed-background-separation',
  'seed-white-balance-color',
  'seed-golden-hour-portraits',
  'seed-low-light-stability',
  'editorial-visual-story-sequence',
  'seed-leading-lines-composition',
  'editorial-exposure-spot-meter-reference-tone',
];
const _query = 'Align the focus plane in macro';
const _expectedQueryIds = <String>['editorial-macro-plane-focus'];
const _samples = 5;
const _warmups = 1;

// Canonical reference uses the exact same FNV-1a over ordered ID code units.
int _integrityDigest(List<String> values) {
  var hash = 0x811c9dc5;
  for (final item in values) {
    for (final unit in item.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    hash ^= 0xff;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}

int _percentile(List<int> samples, double rank) {
  final sorted = [...samples]..sort();
  return sorted[((sorted.length - 1) * rank).ceil()];
}

Future<Map<String, Object>> _measure({
  required String operation,
  required Future<List<String>> Function() perform,
  required List<String> expected,
}) async {
  void verify(List<String> observed) {
    // Independent pinned vector; do not infer correct output from first run.
    if (observed.length != expected.length ||
        List.generate(expected.length, (i) => i).any(
          (i) => observed[i] != expected[i],
        ) ||
        _integrityDigest(observed) != _integrityDigest(expected)) {
      throw StateError('INCONSISTENT_OUTPUT: $operation');
    }
  }

  for (var i = 0; i < _warmups; i++) {
    verify(await perform());
  }
  final timings = <int>[];
  for (var i = 0; i < _samples; i++) {
    final watch = Stopwatch()..start();
    final output = await perform();
    watch.stop();
    verify(output);
    timings.add(watch.elapsedMicroseconds);
  }
  return {
    'operation': operation,
    'warmupIterations': _warmups,
    'sampleMicros': timings,
    'p50Micros': _percentile(timings, 0.50),
    'p95Micros': _percentile(timings, 0.95),
    'outputCount': expected.length,
    'integrityDigest': _integrityDigest(expected),
  };
}

Future<String?> _git(List<String> args) async {
  try {
    final result = await Process.run('git', args);
    if (result.exitCode != 0) return null;
    final value = (result.stdout as String).trim();
    return value.isEmpty ? null : value;
  } on ProcessException {
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('async harness rejects incorrect output rather than timing it', () async {
    await expectLater(
      _measure(
        operation: 'incorrect',
        perform: () async => const ['wrong'],
        expected: const ['expected'],
      ),
      throwsA(isA<StateError>().having(
        (failure) => failure.message, 'message', 'INCONSISTENT_OUTPUT: incorrect',
      )),
    );
  });

  test('offline catalog performance fixture: import, reopen, indexed query', () async {
    final sourceSha = await _git(['rev-parse', 'HEAD']);
    final packageBlob = await _git(['hash-object', bundledCatalogPackageAsset]);
    final lockBlob = await _git(['hash-object', 'pubspec.lock']);
    const testPath = 'test/catalog_performance_fixture_test.dart';
    final testBlob = await _git(['hash-object', testPath]);
    final env = Platform.environment;
    final ci = env['GITHUB_ACTIONS'] == 'true';
    final shaPattern = RegExp(r'^[a-f0-9]{40}$');
    if (ci) {
      expect(sourceSha, matches(shaPattern));
      expect(packageBlob, matches(shaPattern));
      expect(lockBlob, matches(shaPattern));
      expect(testBlob, matches(shaPattern));
      expect(packageBlob, await _git(['rev-parse', 'HEAD:$bundledCatalogPackageAsset']));
      expect(lockBlob, await _git(['rev-parse', 'HEAD:pubspec.lock']));
      expect(testBlob, await _git(['rev-parse', 'HEAD:$testPath']));
      expect(env['GITHUB_RUN_ID'], isNotEmpty);
      expect(env['GITHUB_REPOSITORY'], isNotEmpty);
    }

    expect(bundledCatalogPackageVersion, 5);
    final source = await File(bundledCatalogPackageAsset).readAsString();
    final directory = await Directory.systemTemp.createTemp('framelab-perf-');
    addTearDown(() async { await directory.delete(recursive: true); });
    var fixtureNumber = 0;
    var bundleLoads = 0;

    BundledCatalogBootstrap bootstrap(AppDatabase db) =>
        BundledCatalogBootstrap(
          db,
          textLoader: (_) async {
            bundleLoads++;
            // Read from the exact bundled fixture every cold installation.
            return File(bundledCatalogPackageAsset).readAsString();
          },
          bytesLoader: (key) => File(key).readAsBytes(),
          useInstallCache: true,
        );

    Future<List<String>> readAll(AppDatabase db) async {
      final repo = DriftCatalogRepository(db);
      final ids = <String>[];
      var offset = 0;
      while (true) {
        final page = await repo.getPage(
          locale: const LocaleCode('en'),
          limit: 12,
          offset: offset,
        );
        final pageIds = page.items.map((row) => row.item.id).toList();
        ids.addAll(pageIds);
        expect(ids.length, lessThanOrEqualTo(_expectedPublishedIds.length));
        if (!page.hasMore) break;
        expect(pageIds, isNotEmpty);
        offset += pageIds.length;
      }
      return ids;
    }

    final cold = await _measure(
      operation: 'cold_fresh_db_import_and_paginated_read',
      expected: _expectedPublishedIds,
      perform: () async {
        final file = File('${directory.path}/cold-${++fixtureNumber}.sqlite');
        final db = AppDatabase(NativeDatabase(file));
        try {
          final before = bundleLoads;
          final imported = await bootstrap(db).install();
          expect(imported.inserted, 39);
          expect(imported.updated, 0);
          expect(bundleLoads, before + 1);
          return await readAll(db);
        } finally {
          await db.close();
        }
      },
    );

    final warmFile = File('${directory.path}/warm.sqlite');
    final setup = AppDatabase(NativeDatabase(warmFile));
    try {
      expect((await bootstrap(setup).install()).inserted, 39);
    } finally {
      await setup.close();
    }

    final warm = await _measure(
      operation: 'warm_persisted_db_reopen_cache_hit_paginated_read',
      expected: _expectedPublishedIds,
      perform: () async {
        final reopened = AppDatabase(NativeDatabase(warmFile));
        try {
          final before = bundleLoads;
          final cached = await bootstrap(reopened).install();
          expect((cached.inserted, cached.updated, cached.unchanged), (0, 0, 39));
          expect(bundleLoads, before, reason: 'must not reload the bundle');
          return await readAll(reopened);
        } finally {
          await reopened.close();
        }
      },
    );

    // Hot here means a repeated query on the SAME open SQLite connection,
    // not an asserted application in-memory result cache.
    final active = AppDatabase(NativeDatabase(warmFile));
    addTearDown(active.close);
    final repo = DriftCatalogRepository(active);
    final hot = await _measure(
      operation: 'hot_open_sqlite_repeated_fts_query_no_app_cache_claim',
      expected: _expectedQueryIds,
      perform: () async {
        final page = await repo.getPage(
          locale: const LocaleCode('en'),
          query: _query,
        );
        expect(page.hasMore, isFalse);
        return page.items.map((row) => row.item.id).toList();
      },
    );

    // Immutable input and all three actual consumer results in one machine-
    // readable CI log line. Source does not change just to report timings.
    expect(await File(bundledCatalogPackageAsset).readAsString(), source);
    final repository = env['GITHUB_REPOSITORY'];
    final runId = env['GITHUB_RUN_ID'];
    final receipt = {
      'authority': 'SOURCE_HOST_PERFORMANCE_FIXTURE_NOT_DEVICE_CERTIFIED',
      'referenceSha': 'be73f82f3006687340b6078e18035722b0e968c4',
      'sourceSHA': sourceSha,
      'fixtureId': 'framelab-bundled-catalog-v5',
      'generatorVersion': 1,
      'distribution': 'actual_immutable_bundle_no_rng',
      'seed': null,
      'bundleGitBlob': packageBlob,
      'lockfileGitBlob': lockBlob,
      'testGitBlob': testBlob,
      'catalogSourceCount': 39,
      'expectedPublishedCount': _expectedPublishedIds.length,
      'expectedQueryCount': _expectedQueryIds.length,
      'runnerProfile': {
        'os': Platform.operatingSystem,
        'osVersion': Platform.operatingSystemVersion,
        'runnerOS': env['RUNNER_OS'],
        'runnerArch': env['RUNNER_ARCH'],
        'imageOS': env['ImageOS'],
        'imageVersion': env['ImageVersion'],
        'dart': Platform.version,
      },
      'workflowRunURL': repository == null || runId == null
          ? null
          : 'https://github.com/$repository/actions/runs/$runId',
      'runAttempt': env['GITHUB_RUN_ATTEMPT'],
      'thresholdPolicy': 'correctness_only_no_latency_threshold',
      'results': [cold, warm, hot],
    };
    // ignore: avoid_print
    print('FRAMELAB_PERFORMANCE_RECEIPT ${jsonEncode(receipt)}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}

