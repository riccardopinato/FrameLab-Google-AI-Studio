import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/app/frame_lab_app.dart';
import 'package:framelab/core/database/app_database.dart';
import 'package:framelab/features/catalog/data/drift_catalog_repository.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';
import 'package:framelab/features/editorial/data/bundled_catalog_bootstrap.dart';

const _locale = LocaleCode('it');
const _articleId = 'editorial-exposure-read-histogram-highlights';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a failed catalog install is retried and subsequent reads share readiness', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final source = await File(bundledCatalogPackageAsset).readAsString();
    final firstLoad = Completer<String>();
    final secondLoad = Completer<String>();
    var loads = 0;
    final bootstrap = BundledCatalogBootstrap(
      database,
      textLoader: (_) {
        loads++;
        return loads == 1 ? firstLoad.future : secondLoad.future;
      },
      bytesLoader: (key) => File(key).readAsBytes(),
    );
    final repository = BootstrappedCatalogRepository(
      DriftCatalogRepository(database),
      bootstrap.install,
    );

    final firstRead = repository.getPage(locale: _locale);
    final failure = expectLater(firstRead, throwsStateError);
    firstLoad.completeError(StateError('synthetic transient asset failure'));
    await failure;
    expect(loads, 1);

    final recovery = Future.wait([
      repository.getPage(locale: _locale, query: 'istogramma', limit: 100),
      repository.getPublishedById(_articleId, locale: _locale),
      repository.watchPublished(locale: _locale).first,
    ]);
    // All callers are admitted before the shared loader completes.
    secondLoad.complete(source);
    final results = await recovery;
    expect(loads, 2);
    final page = results[0] as CatalogPage;
    expect(page.items.map((item) => item.item.id), contains(_articleId));
    expect((results[1] as LocalizedContent?)?.item.id, _articleId);
    final watchedItems = results[2] as List<LocalizedContent>;
    expect(watchedItems.map((item) => item.item.id), contains(_articleId));

    expect(
      (await repository.getPublishedById(_articleId, locale: _locale))?.item.id,
      _articleId,
    );
    expect(loads, 2);
  });

  test('an early asset failure stays observable and is not cached across retry', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final source = await File(bundledCatalogPackageAsset).readAsString();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    rootBundle.evict(bundledCatalogPackageAsset);
    addTearDown(() {
      messenger.setMockMessageHandler('flutter/assets', null);
      rootBundle.evict(bundledCatalogPackageAsset);
    });
    final firstAssetRequest = Completer<void>();
    var loads = 0;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      expect(const StringCodec().decodeMessage(message), bundledCatalogPackageAsset);
      loads++;
      if (loads == 1) {
        firstAssetRequest.complete();
        return null;
      }
      return const StringCodec().encodeMessage(source);
    });
    final bootstrap = BundledCatalogBootstrap(
      database,
      bytesLoader: (key) => File(key).readAsBytes(),
    );
    final repository = BootstrappedCatalogRepository(
      DriftCatalogRepository(database),
      bootstrap.install,
    );

    // Simulate onboarding: the first failure completes before any catalog
    // request. An unhandled Future error would fail this host test.
    await firstAssetRequest.future;
    await Future<void>.delayed(Duration.zero);
    await expectLater(repository.getPage(locale: _locale), throwsA(isA<FlutterError>()));
    expect(loads, 1);
    expect(
      (await repository.getPublishedById(_articleId, locale: _locale))?.item.id,
      _articleId,
    );
    expect(loads, 2);
  });

  test('synchronous installer failure is observed and next call can recover', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    var attempts = 0;
    final repository = BootstrappedCatalogRepository(
      DriftCatalogRepository(database),
      () {
        if (++attempts == 1) throw StateError('synthetic synchronous failure');
        return Future<void>.value();
      },
    );
    await expectLater(repository.getPage(locale: _locale), throwsStateError);
    expect((await repository.getPage(locale: _locale)).items, isEmpty);
    expect(attempts, 2);
  });
}
