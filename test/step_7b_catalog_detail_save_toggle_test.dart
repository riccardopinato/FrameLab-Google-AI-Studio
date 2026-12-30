import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';
import 'package:framelab/features/catalog/domain/catalog_repository.dart';
import 'package:framelab/features/catalog/presentation/catalog_detail_page.dart';
import 'package:framelab/features/catalog/presentation/catalog_scope.dart';
import 'package:framelab/features/library/domain/library_models.dart';
import 'package:framelab/features/library/domain/library_repository.dart';
import 'package:framelab/features/library/presentation/library_scope.dart';
import 'package:framelab/l10n/app_localizations.dart';

const _toggleKey = ValueKey('catalog-detail-save-toggle');

void main() {
  testWidgets('same detail State changes content and save target together', (
    tester,
  ) async {
    final catalog = _FakeCatalogRepository();
    final library = _FakeLibraryRepository();
    final currentId = ValueNotifier<String?>('detail');
    addTearDown(library.dispose);
    addTearDown(currentId.dispose);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('it'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LibraryScope(
        repository: library,
        child: CatalogScope(
          repository: catalog,
          child: ValueListenableBuilder<String?>(
            valueListenable: currentId,
            builder: (context, id, child) => CatalogDetailPage(contentId: id),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final detailState = tester.state(find.byType(CatalogDetailPage));
    library.emit(_savedItem());
    await tester.pump();
    expect(find.text('Titolo dettaglio'), findsOneWidget);
    expect(find.text('Salvato'), findsOneWidget);

    currentId.value = 'second';
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(CatalogDetailPage)), same(detailState));
    expect(catalog.detailIds, ['detail', 'second']);
    expect(library.watchIds, ['detail', 'second']);
    expect(find.text('Titolo dettaglio'), findsNothing);
    expect(find.text('Titolo second'), findsOneWidget);
    expect(_toggle(tester).onPressed, isNull);
    library.emit(null);
    await tester.pump();
    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    expect(library.saveIds, ['second']);
    expect(library.removeCalls, 0);

    currentId.value = null;
    await tester.pumpAndSettle();
    expect(find.byKey(_toggleKey), findsNothing);
    expect(find.text('Titolo second'), findsNothing);
    currentId.value = 'detail';
    await tester.pumpAndSettle();
    expect(catalog.detailIds, ['detail', 'second', 'detail']);
    expect(library.watchIds, ['detail', 'second', 'detail']);
    expect(find.text('Titolo dettaglio'), findsOneWidget);
    expect(_toggle(tester).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('same detail ID rejects old catalog repository completion', (
    tester,
  ) async {
    final pending = Completer<CatalogDetail?>();
    final first = _FakeCatalogRepository(pendingDetail: pending);
    final second = _FakeCatalogRepository(title: 'Nuovo catalogo');
    final active = ValueNotifier<CatalogRepository>(first);
    addTearDown(active.dispose);

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('it'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ValueListenableBuilder<CatalogRepository>(
        valueListenable: active,
        builder: (context, repository, child) => CatalogScope(
          repository: repository,
          child: const CatalogDetailPage(contentId: 'detail'),
        ),
      ),
    ));
    await tester.pump();
    final detailState = tester.state(find.byType(CatalogDetailPage));
    expect(first.detailIds, ['detail']);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    active.value = second;
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(CatalogDetailPage)), same(detailState));
    expect(second.detailIds, ['detail']);
    expect(find.text('Nuovo catalogo'), findsOneWidget);
    pending.complete(_detail(title: 'Vecchio catalogo'));
    await tester.pumpAndSettle();
    expect(find.text('Vecchio catalogo'), findsNothing);
    expect(find.text('Nuovo catalogo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the toggle for a loaded detail with LibraryScope', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    addTearDown(library.dispose);

    await _pumpDetail(tester, library: library);
    library.emit(null);
    await tester.pump();

    expect(find.byKey(_toggleKey), findsOneWidget);
  });

  testWidgets('read error is not an unsaved snapshot and retry restores real state', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    addTearDown(library.dispose);
    await _pumpDetail(tester, library: library);
    library.emitError();
    await tester.pump();
    expect(_toggle(tester).onPressed, isNull);
    await tester.tap(find.byKey(_toggleKey));
    await tester.pump();
    expect(library.saveCalls, 0);
    expect(library.removeCalls, 0);

    expect(library.watchIds, ['detail']);
    final retry = find.byKey(
      const ValueKey('catalog-detail-save-read-retry'),
    );
    await tester.ensureVisible(retry);
    expect(retry.hitTestable(), findsOneWidget);
    await tester.tap(retry);
    await tester.runAsync(() async {
      await Future<void>.value();
    });
    // Retry now awaits cancellation before opening the replacement watch.
    // The test double broadcasts synchronously and drops events with no
    // listener; observe actual re-subscription before emitting its snapshot.
    for (var frame = 0; frame < 40 && library.watchIds.length < 2; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(library.watchIds, ['detail', 'detail']);
    expect(_toggle(tester).onPressed, isNull);
    expect(library.saveCalls, 0);
    expect(library.removeCalls, 0);
    library.emit(_savedItem());
    await tester.pump();
    expect(find.text('Salvato'), findsOneWidget);
    expect(_toggle(tester).onPressed, isNotNull);
    expect(
      find.byKey(const ValueKey('catalog-detail-save-read-retry')),
      findsNothing,
    );
  });

  testWidgets('later read error disables removal from stale saved state', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    addTearDown(library.dispose);
    await _pumpDetail(tester, library: library);
    library.emit(_savedItem());
    await tester.pump();
    library.emitError();
    await tester.pump();
    expect(_toggle(tester).onPressed, isNull);
    await tester.tap(find.byKey(_toggleKey));
    await tester.pump();
    expect(library.removeCalls, 0);
    library.emit(null);
    await tester.pump();
    expect(find.text('Salva'), findsOneWidget);
    expect(_toggle(tester).onPressed, isNotNull);
  });

  testWidgets('omits the toggle when LibraryScope is unavailable', (
    tester,
  ) async {
    await _pumpDetail(tester);

    expect(find.byKey(_toggleKey), findsNothing);
    expect(find.text('Titolo dettaglio'), findsOneWidget);
  });

  testWidgets(
    'renders localized unsaved label, outline icon, tooltip and semantics',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final library = _FakeLibraryRepository();
      addTearDown(library.dispose);

      await _pumpDetail(tester, library: library);
      library.emit(null);
      await tester.pump();

      expect(find.text('Salva'), findsOneWidget);
      expect(find.byIcon(Icons.bookmark_outline), findsOneWidget);
      expect(find.byTooltip('Salva'), findsOneWidget);
      expect(find.bySemanticsLabel('Salva'), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets('renders the localized saved label and filled icon', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    addTearDown(library.dispose);

    await _pumpDetail(tester, library: library);
    library.emit(_savedItem());
    await tester.pump();

    expect(find.text('Salvato'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_outline), findsNothing);
  });

  testWidgets('tapping Save invokes exactly one save operation', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    addTearDown(library.dispose);

    await _pumpDetail(tester, library: library);
    library.emit(null);
    await tester.pump();
    await tester.tap(find.byKey(_toggleKey));
    await tester.pump();

    expect(library.saveCalls, 1);
    expect(library.removeCalls, 0);
  });

  testWidgets('Saved asks before removing the complete archive entry', (tester) async {
    final library = _FakeLibraryRepository();
    addTearDown(library.dispose);

    await _pumpDetail(tester, library: library);
    library.emit(SavedItem(
      id: 'saved-detail',
      contentId: 'detail',
      note: 'Personal archive note',
      status: SavedItemStatus.completed,
      collectionId: 'collection',
      savedAtUtc: DateTime.utc(2026),
      updatedAtUtc: DateTime.utc(2026),
    ));
    await tester.pump();
    await tester.tap(find.byKey(_toggleKey));
    await tester.pump();

    final l10n = AppLocalizations.of(tester.element(find.byKey(_toggleKey)))!;
    await tester.pumpAndSettle();
    expect(find.text(l10n.libraryRemoveMessage), findsOneWidget);
    expect(library.removeCalls, 0);
    await tester.tap(find.text(l10n.libraryCancel));
    await tester.pumpAndSettle();
    expect(find.text('Salvato'), findsOneWidget);
    expect(library.removeCalls, 0);
    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.libraryRemoveAction));
    await tester.pumpAndSettle();

    expect(library.saveCalls, 0);
    expect(library.removeCalls, 1);
    expect(library.removeExpected?.note, 'Personal archive note');
    expect(library.removeExpected?.id, 'saved-detail');
  });

  testWidgets('Saved rejects a stale confirmation and duplicate tap', (tester) async {
    final library = _FakeLibraryRepository();
    addTearDown(library.dispose);
    await _pumpDetail(tester, library: library);
    library.emit(_savedItem());
    await tester.pump();
    final onPressed = _toggle(tester).onPressed!;
    final l10n = AppLocalizations.of(tester.element(find.byKey(_toggleKey)))!;
    onPressed();
    onPressed();
    await tester.pumpAndSettle();
    expect(find.text(l10n.libraryRemoveMessage), findsOneWidget);
    library.emit(SavedItem(
      id: 'saved-detail',
      contentId: 'detail',
      note: 'New personal note',
      savedAtUtc: DateTime.utc(2026),
      updatedAtUtc: DateTime.utc(2026),
    ));
    await tester.pump();
    await tester.tap(find.text(l10n.libraryRemoveAction));
    await tester.pumpAndSettle();
    expect(library.removeCalls, 0);
    expect(library.saveCalls, 0);
    expect(find.text('Salvato'), findsOneWidget);
  });

  testWidgets('disables the control while saving and removing', (tester) async {
    final library = _FakeLibraryRepository();
    addTearDown(library.dispose);
    final save = Completer<SavedItem>();
    library.saveCompleter = save;

    await _pumpDetail(tester, library: library);
    library.emit(null);
    await tester.pump();
    await tester.tap(find.byKey(_toggleKey));
    await tester.pump();

    expect(_toggle(tester).onPressed, isNull);
    expect(find.text('Salva'), findsOneWidget);

    final saved = _savedItem();
    save.complete(saved);
    await tester.pump();
    library.emit(saved);
    await tester.pump();

    final remove = Completer<void>();
    library.removeCompleter = remove;
    final l10n = AppLocalizations.of(tester.element(find.byKey(_toggleKey)))!;
    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.libraryRemoveAction));
    await tester.pumpAndSettle();

    expect(_toggle(tester).onPressed, isNull);
    expect(find.text('Salvato'), findsOneWidget);

    remove.complete();
    await tester.pump();
    library.emit(null);
    await tester.pump();
    expect(_toggle(tester).onPressed, isNotNull);
  });

  testWidgets(
    'keeps the unsaved state after an error and allows a successful retry',
    (tester) async {
      final library = _FakeLibraryRepository()
        ..saveFailuresRemaining = 1
        ..emitOnSuccessfulSave = true;
      addTearDown(library.dispose);

      await _pumpDetail(tester, library: library);
      library.emit(null);
      await tester.pump();
      await tester.tap(find.byKey(_toggleKey));
      await tester.pumpAndSettle();

      expect(library.saveCalls, 1);
      expect(find.text('Salva'), findsOneWidget);
      expect(find.byIcon(Icons.bookmark_outline), findsOneWidget);
      expect(
        find.text('Impossibile aggiornare il salvataggio. Riprova.'),
        findsOneWidget,
      );
      expect(_toggle(tester).onPressed, isNotNull);

      await tester.tap(find.byKey(_toggleKey));
      await tester.pumpAndSettle();

      expect(library.saveCalls, 2);
      expect(find.text('Salvato'), findsOneWidget);
      expect(
        find.text('Impossibile aggiornare il salvataggio. Riprova.'),
        findsNothing,
      );
    },
  );
}

OutlinedButton _toggle(WidgetTester tester) =>
    tester.widget<OutlinedButton>(find.byKey(_toggleKey));

Future<void> _pumpDetail(
  WidgetTester tester, {
  _FakeLibraryRepository? library,
}) async {
  Widget home = CatalogScope(
    repository: _FakeCatalogRepository(),
    child: const CatalogDetailPage(contentId: 'detail'),
  );
  if (library != null) {
    home = LibraryScope(repository: library, child: home);
  }
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('it'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

SavedItem _savedItem() => SavedItem(
  id: 'saved-detail',
  contentId: 'detail',
  savedAtUtc: DateTime.utc(2026),
  updatedAtUtc: DateTime.utc(2026),
);

CatalogDetail _detail({String id = 'detail', String title = 'Titolo dettaglio'}) => CatalogDetail(
  content: LocalizedContent(
    item: ContentItem(
      id: id,
      type: ContentType.guide,
      primaryCategory: 'exposure',
      difficulty: Difficulty.beginner,
      premium: false,
      canonicalLocale: const LocaleCode('en'),
      editorialStatus: EditorialStatus.published,
      version: 1,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
    translation: ContentTranslation(
      id: '$id-it',
      contentId: id,
      locale: const LocaleCode('it'),
      title: title,
      summary: 'Sommario dettaglio',
      body: 'Corpo completo del dettaglio',
      status: TranslationStatus.published,
      method: TranslationMethod.human,
      sourceVersion: 1,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
    tags: const [],
  ),
  tags: const [],
  sources: const [],
);

class _FakeCatalogRepository implements CatalogRepository {
  _FakeCatalogRepository({this.pendingDetail, this.title});
  final Completer<CatalogDetail?>? pendingDetail;
  final String? title;
  final detailIds = <String>[];

  @override
  Future<CatalogDetail?> getPublishedDetailById(
    String id, {
    required LocaleCode locale,
  }) async {
    detailIds.add(id);
    final pending = pendingDetail;
    if (pending != null) return pending.future;
    return _detail(
      id: id,
      title: title ?? (id == 'detail' ? 'Titolo dettaglio' : 'Titolo $id'),
    );
  }

  @override
  Future<CatalogPage> getPage({
    required LocaleCode locale,
    String query = '',
    CatalogFilter filter = const CatalogFilter(),
    int limit = 20,
    int offset = 0,
  }) async => const CatalogPage(items: [], hasMore: false);

  @override
  Future<List<LocalizedContent>> getPublished({
    required LocaleCode locale,
    CatalogFilter filter = const CatalogFilter(),
  }) async => const [];

  @override
  Future<LocalizedContent?> getPublishedById(
    String id, {
    required LocaleCode locale,
  }) async => null;

  @override
  Stream<List<LocalizedContent>> watchPublished({
    required LocaleCode locale,
    CatalogFilter filter = const CatalogFilter(),
  }) => const Stream.empty();
}

class _FakeLibraryRepository implements LibraryRepository {
  final _savedItem = StreamController<SavedItem?>.broadcast(sync: true);

  int saveCalls = 0;
  final saveIds = <String>[];
  final watchIds = <String>[];
  int removeCalls = 0;
  SavedItem? removeExpected;
  int saveFailuresRemaining = 0;
  bool emitOnSuccessfulSave = false;
  Completer<SavedItem>? saveCompleter;
  Completer<void>? removeCompleter;

  void emit(SavedItem? item) => _savedItem.add(item);
  void emitError() => _savedItem.addError(StateError('read failed'));

  Future<void> dispose() => _savedItem.close();

  @override
  Stream<SavedItem?> watchSavedItem(String contentId) {
    watchIds.add(contentId);
    return _savedItem.stream;
  }

  @override
  Future<SavedItem> save(String contentId, {String? collectionId}) async {
    saveCalls += 1;
    saveIds.add(contentId);
    if (saveFailuresRemaining > 0) {
      saveFailuresRemaining -= 1;
      throw StateError('save failed');
    }
    final pending = saveCompleter;
    final saved = pending == null ? _savedItemValue(contentId) : await pending.future;
    if (emitOnSuccessfulSave) emit(saved);
    return saved;
  }

  SavedItem _savedItemValue(String contentId) => SavedItem(
    id: 'saved-$contentId',
    contentId: contentId,
    savedAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
  );

  @override
  Future<void> remove(String contentId, {SavedItem? expected}) async {
    removeCalls += 1;
    removeExpected = expected;
    final pending = removeCompleter;
    if (pending != null) await pending.future;
  }

  @override
  Stream<List<SavedItem>> watchSavedItems() => const Stream.empty();

  @override
  Future<List<SavedItem>> getSavedItems({
    SavedItemStatus? status,
    String? collectionId,
  }) async => const [];

  @override
  Future<void> assignCollection(String contentId, String? collectionId) async {}

  @override
  Future<Collection> createCollection(String name) =>
      throw UnsupportedError('not used');

  @override
  Future<void> deleteCollection(String id, {Collection? expected}) async {}

  @override
  Future<void> renameCollection(String id, String name, {Collection? expected}) async {}

  @override
  Future<void> updateDetails(
    String contentId, {
    required String? note,
    required SavedItemStatus status,
    required String? collectionId,
    SavedItem? expected,
  }) async {}

  @override
  Future<void> updateNote(String contentId, String? note) async {}

  @override
  Future<void> updateStatus(String contentId, SavedItemStatus status) async {}

  @override
  Stream<List<CollectionWithCount>> watchCollections() => const Stream.empty();
}
