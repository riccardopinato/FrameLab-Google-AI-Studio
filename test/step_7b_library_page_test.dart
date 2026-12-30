import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/app/router/app_routes.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';
import 'package:framelab/features/catalog/domain/catalog_repository.dart';
import 'package:framelab/features/catalog/presentation/catalog_scope.dart';
import 'package:framelab/features/library/domain/library_models.dart';
import 'package:framelab/features/library/domain/library_repository.dart';
import 'package:framelab/features/library/presentation/library_page.dart';
import 'package:framelab/features/library/presentation/library_scope.dart';
import 'package:framelab/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('shows saved cards in repository order and opens the detail', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);

    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit([_saved('b', 2), _saved('a', 1)]);
    await _flush(tester);

    expect(find.text('Title b').evaluate().single, isNotNull);
    expect(
      tester.getTopLeft(find.text('Title b')).dy,
      lessThan(tester.getTopLeft(find.text('Title a')).dy),
    );

    await tester.tap(
      find.bySemanticsLabel(
        RegExp(
          r'^Open saved content: Title b\. Status: To try\. '
          r'Personal note: No note$',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('detail:b'), findsOneWidget);
  });

  testWidgets('shows localized empty and recoverable error states', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);

    await _pumpLibrary(
      tester,
      library: library,
      catalog: catalog,
      locale: const Locale('it'),
    );
    library.emit(const []);
    await _flush(tester);

    expect(find.text('Nessun contenuto salvato'), findsOneWidget);
    expect(
      find.text('Salva un contenuto dal catalogo per ritrovarlo qui.'),
      findsOneWidget,
    );

    catalog.failuresRemaining = 1;
    library.emit([_saved('a', 1)]);
    await _flush(tester);
    expect(find.text('Archivio non disponibile'), findsOneWidget);

    await tester.tap(find.text('Riprova'));
    await _flush(tester);
    expect(find.text('Titolo a'), findsOneWidget);
  });

  testWidgets('keeps Italian semantics usable with large text', (tester) async {
    final semantics = tester.ensureSemantics();
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);

    await _pumpLibrary(
      tester,
      library: library,
      catalog: catalog,
      locale: const Locale('it'),
      textScaler: const TextScaler.linear(2),
    );
    library.emit([
      _saved(
        'a',
        1,
        note: 'Provare con luce laterale',
        status: SavedItemStatus.completed,
        collectionId: 'portraits',
      ),
    ]);
    library.emitCollections([_collection('portraits', 'Ritratti')]);
    await _flush(tester);

    expect(find.text('Archivio'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Apri contenuto salvato: Titolo a\. Stato: Completato\. '
          r'Nota personale: Provare con luce laterale\. Raccolta: Ritratti$',
        ),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('fits long German copy in a compact dark viewport at 2x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 960);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);

    await _pumpLibrary(
      tester,
      library: library,
      catalog: catalog,
      locale: const Locale('de'),
      textScaler: const TextScaler.linear(2),
      themeMode: ThemeMode.dark,
    );
    library.emit([_saved('a', 1, note: 'Eine hilfreiche persönliche Notiz')]);
    await _flush(tester);

    expect(
      find.text('Gespeicherte Inhalte und Notizen durchsuchen'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('searches the library and opens the personal item editor', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);

    await _pumpLibrary(tester, library: library, catalog: catalog);
    final opened = _saved('b', 2);
    library.emit([_saved('a', 1), opened]);
    await _flush(tester);

    await tester.enterText(find.byType(TextField).first, 'Title b');
    await tester.pump();
    expect(find.text('Title a'), findsNothing);
    expect(find.text('Title b'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Edit Title b'));
    await tester.pumpAndSettle();
    expect(find.text('Personal note'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Collection'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Personal reminder');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(library.detailUpdateCalls, 1);
    expect(library.lastNote, 'Personal reminder');
    expect(library.detailsExpected, same(opened));
  });

  for (final removed in [false, true]) {
    testWidgets('stale card edit preserves identity after refresh (removed: $removed)',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final library = _FakeLibraryRepository();
      final catalog = _FakeCatalogRepository();
      addTearDown(library.dispose);
      await _pumpLibrary(tester, library: library, catalog: catalog);
      final a = _saved('a', 2, note: 'Original A note');
      final b = _saved('b', 1, note: 'Original B note');
      library.emit([a, b]);
      await _flush(tester);
      final editA = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Edit Title a',
      );
      expect(editA, findsOneWidget);
      final oldEdit = tester.widget<IconButton>(editA).onPressed!;
      // A repository emission may invalidate a retained tap/semantics
      // callback. Deliberately invoke the previous card callback rather
      // than retrieving the newly rendered button at the same list index.
      library.emit(removed ? [b] : [b, a]);
      await _flush(tester);
      if (removed) {
        expect(find.text('Title a'), findsNothing);
      } else {
        expect(
          tester.getTopLeft(find.text('Title b')).dy,
          lessThan(tester.getTopLeft(find.text('Title a')).dy),
        );
      }
      oldEdit();
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      if (removed) {
        expect(dialog, findsNothing);
        expect(library.detailUpdateCalls, 0);
        expect(library.removedIds, isEmpty);
      } else {
        expect(
          find.descendant(of: dialog, matching: find.text('Edit Title a')),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextFormField).last, 'Updated A');
        await tester.tap(find.widgetWithText(FilledButton, 'Save'));
        await tester.pumpAndSettle();
        expect(library.detailUpdateCalls, 1);
        expect(library.lastContentId, 'a');
        expect(library.detailsExpected, same(a));
        expect(library.lastNote, 'Updated A');
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('unavailable content preserves editable archive details', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository()..unavailableIds.add('missing');
    final semantics = tester.ensureSemantics();
    addTearDown(library.dispose);

    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit([
      _saved(
        'missing',
        1,
        note: 'Practice with reflections',
        status: SavedItemStatus.completed,
        collectionId: 'portraits',
      ),
    ]);
    library.emitCollections([_collection('portraits', 'Portraits')]);
    await _flush(tester);

    expect(find.text('Saved content unavailable'), findsOneWidget);
    expect(find.text('Practice with reflections'), findsOneWidget);
    expect(find.text('Completed'), findsWidgets);
    expect(find.text('Collection: Portraits'), findsOneWidget);
    expect(find.text('Title missing'), findsNothing);
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Saved content unavailable\. .*Personal note: Practice'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Open saved content: .*')),
      findsNothing,
    );

    await tester.ensureVisible(find.text('Saved content unavailable'));
    await tester.tapAt(tester.getCenter(find.text('Saved content unavailable')));
    await tester.pumpAndSettle();
    expect(find.text('detail:missing'), findsNothing);
    expect(find.byKey(const ValueKey('library-list')), findsOneWidget);

    await tester.tap(find.byTooltip('Edit Saved content unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('Practice with reflections'), findsWidgets);
    await tester.enterText(find.byType(TextField).last, 'Updated reminder');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(library.detailUpdateCalls, 1);
    expect(library.lastNote, 'Updated reminder');
    expect(library.lastContentId, 'missing');
    expect(library.lastStatus, SavedItemStatus.completed);
    expect(library.lastCollectionId, 'portraits');

    await tester.tap(find.byTooltip('Edit Saved content unavailable'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(library.removedIds, isEmpty);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(library.removedIds, ['missing']);
    expect(library.removeExpected?.contentId, 'missing');
    semantics.dispose();
  });

  testWidgets('keeps archive search and focus during a saved-items refresh', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);
    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit([_saved('a', 1)]);
    await _flush(tester);

    final search = find.descendant(
      of: find.byKey(const ValueKey('library-list')),
      matching: find.byType(TextField),
    );
    final oldHintFinder = find.widgetWithText(
      TextField,
      'Search saved content and notes',
    );
    await tester.enterText(search, 'Sunset');
    await tester.pump();
    expect(tester.widget<TextField>(oldHintFinder).controller!.text, 'Sunset');
    expect(find.text('No saved content found'), findsOneWidget);

    // Reproduce a real saved-items stream update between enterText and the
    // next rendered frame, while localized catalog I/O is still pending.
    await tester.enterText(search, 'Sunset');
    final pendingRead = Completer<void>();
    catalog.pendingRead = pendingRead;
    library.emit([_saved('a', 2, note: 'Sunset checklist')]);
    await tester.pump();
    expect(tester.widget<TextField>(search).controller!.text, 'Sunset');
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    expect(find.text('Title a'), findsNothing);

    pendingRead.complete();
    await _flush(tester);
    expect(find.text('Title a'), findsOneWidget);
    expect(find.text('Sunset checklist'), findsOneWidget);
  });

  testWidgets('failed item save is visible within editor and preserves input', (tester) async {
    final library = _FakeLibraryRepository()..failDetail = true;
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);
    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit([_saved('a', 1)]);
    await _flush(tester);
    await tester.tap(find.byTooltip('Edit Title a'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'retained reminder');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(find.descendant(of: dialog, matching: find.text('The change could not be saved. Try again.')), findsOneWidget);
    expect(find.descendant(of: dialog, matching: find.text('retained reminder')), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed, isNotNull);
    expect(library.detailUpdateCalls, 1);
    library.failDetail = false;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(library.detailUpdateCalls, 2);
    expect(library.lastNote, 'retained reminder');
  });

  testWidgets('failed collection create is visible in name dialog and preserves name', (tester) async {
    final library = _FakeLibraryRepository()..failCollection = true;
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);
    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit(const []);
    await _flush(tester);
    await tester.tap(find.text('Manage collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New collection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Street');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog).last;
    expect(find.descendant(of: dialog, matching: find.text('The change could not be saved. Try again.')), findsOneWidget);
    expect(find.descendant(of: dialog, matching: find.text('Street')), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save').last).onPressed, isNotNull);
    expect(library.collectionWriteCalls, 1);
    library.failCollection = false;
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsNothing);
    expect(library.collectionWriteCalls, 2);
  });

  testWidgets('collection error keeps last loaded archive visible and read only', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);
    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit([_saved('a', 1, note: 'Last valid note', collectionId: 'portraits')]);
    library.emitCollections([_collection('portraits', 'Portraits')]);
    await _flush(tester);
    library.emitCollectionError();
    await _flush(tester);
    expect(find.text('Library unavailable'), findsOneWidget);
    expect(find.text('Title a'), findsOneWidget);
    expect(find.text('Last valid note'), findsOneWidget);
    final edit = find.widgetWithIcon(IconButton, Icons.edit_outlined);
    expect(tester.widget<IconButton>(edit).onPressed, isNull);
    final manage = find.ancestor(of: find.text('Manage collections'), matching: find.byWidgetPredicate((w) => w is OutlinedButton));
    expect(tester.widget<OutlinedButton>(manage).onPressed, isNull);
    await tester.tap(find.text('Title a'));
    await tester.pump();
    expect(find.text('detail:a'), findsNothing);
    final retry = find.widgetWithText(FilledButton, 'Try again');
    expect(library.collectionListenCount, 1);
    expect(tester.widget<FilledButton>(retry).onPressed, isNotNull);
    await tester.ensureVisible(retry);
    await tester.pump();
    expect(retry.hitTestable(), findsOneWidget);
    await tester.tap(retry.hitTestable());
    // Broadcast streams drop emissions when there are no listeners. Wait
    // for the actual fresh subscription (not an arbitrary elapsed delay).
    expect(library.collectionCancelCount, 1,
        reason: 'Retry must actually cancel the failed stream synchronously');
    // Dart sync broadcast cancel completes on the cached root-zone future;
    // pump alone advances the fake widget zone, not its real microtasks.
    for (var frame = 0; frame < 10 && library.collectionListenCount < 2; frame++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pump();
    }
    expect(library.collectionListenCount, 2,
        reason: 'Retry must actually reattach the failed collection stream');
    expect(find.text('Library unavailable'), findsOneWidget,
        reason: 'Resubscribing alone must not clear the read failure');
    library.emitCollections([_collection('portraits', 'Portraits')]);
    await _flush(tester);
    expect(find.text('Library unavailable'), findsNothing);
    expect(tester.widget<IconButton>(edit).onPressed, isNotNull);
  });

  testWidgets('catalog retry retains old snapshot until fresh data succeeds', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);
    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit([_saved('a', 1, note: 'Previous note')]);
    await _flush(tester);
    catalog.failuresRemaining = 1;
    library.emit([_saved('a', 2, note: 'Updated note')]);
    await _flush(tester);
    expect(find.text('Library unavailable'), findsOneWidget);
    expect(find.text('Previous note'), findsOneWidget);
    expect(find.text('Updated note'), findsNothing);
    final edit = find.widgetWithIcon(IconButton, Icons.edit_outlined);
    expect(tester.widget<IconButton>(edit).onPressed, isNull);
    final pendingRead = Completer<void>();
    catalog.pendingRead = pendingRead;
    await tester.tap(find.text('Try again'));
    await _flush(tester);
    expect(find.text('Previous note'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Try again')).onPressed, isNull);
    pendingRead.complete();
    await _flush(tester);
    expect(find.text('Library unavailable'), findsNothing);
    expect(find.text('Previous note'), findsNothing);
    expect(find.text('Updated note'), findsOneWidget);
    expect(tester.widget<IconButton>(edit).onPressed, isNotNull);
  });

  for (final removed in [false, true]) {
    testWidgets('stale editor after recovery cannot write (removed: $removed)', (tester) async {
      final library = _FakeLibraryRepository();
      final catalog = _FakeCatalogRepository();
      addTearDown(library.dispose);
      await _pumpLibrary(tester, library: library, catalog: catalog);
      library.emit([_saved('a', 1, note: 'Original')]);
      library.emitCollections([_collection('portraits', 'Portraits')]);
      await _flush(tester);
      await tester.tap(find.byTooltip('Edit Title a'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Unsaved input');
      final save = find.widgetWithText(FilledButton, 'Save');
      final remove = find.widgetWithText(TextButton, 'Remove');
      final oldSave = tester.widget<FilledButton>(save).onPressed!;
      final oldRemove = tester.widget<TextButton>(remove).onPressed!;
      library.emitCollectionError();
      await _flush(tester);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      library.emit(removed ? const [] : [_saved('a', 2, note: 'New external note')]);
      library.emitCollections([_collection('portraits', 'Portraits')]);
      await _flush(tester);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      expect(tester.widget<TextButton>(remove).onPressed, isNull);
      expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Try loading your saved content again.')), findsOneWidget);
      expect(find.text('Unsaved input'), findsOneWidget);
      // Even a callback captured before the failure must not write.
      oldSave(); oldRemove();
      await _flush(tester);
      expect(library.detailUpdateCalls, 0);
      expect(library.removedIds, isEmpty);
    });
  }

  for (final removed in [false, true]) {
    testWidgets('stale collection rename is blocked after recovery (removed: $removed)', (tester) async {
      final library = _FakeLibraryRepository();
      final catalog = _FakeCatalogRepository();
      addTearDown(library.dispose);
      await _pumpLibrary(tester, library: library, catalog: catalog);
      library.emit(const []);
      library.emitCollections([_collection('portrait', 'Original')]);
      await _flush(tester);
      await tester.tap(find.text('Manage collections'));
      await tester.pumpAndSettle();
      final rename = find.widgetWithIcon(IconButton, Icons.edit_outlined);
      final delete = find.widgetWithIcon(IconButton, Icons.delete_outline);
      final oldRename = tester.widget<IconButton>(rename).onPressed!;
      final oldDelete = tester.widget<IconButton>(delete).onPressed!;
      await tester.tap(rename);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, 'Unsaved name');
      final save = find.widgetWithText(FilledButton, 'Save').last;
      final oldSave = tester.widget<FilledButton>(save).onPressed!;
      library.emitCollectionError();
      await _flush(tester);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      library.emitCollections(removed ? const [] : [_collection('portrait', 'External edit')]);
      await _flush(tester);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      expect(find.descendant(of: find.byType(AlertDialog).last, matching: find.text('Try loading your saved content again.')), findsOneWidget);
      expect(find.text('Unsaved name'), findsOneWidget);
      oldSave();
      await _flush(tester);
      expect(library.renameCalls, 0);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      oldRename(); oldDelete();
      await _flush(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(library.renameCalls, 0);
      expect(library.deleteCalls, 0);
    });
  }

  testWidgets('delete confirmation rechecks collection identity after recovery', (tester) async {
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);
    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit(const []);
    library.emitCollections([_collection('portrait', 'Original')]);
    await _flush(tester);
    await tester.tap(find.text('Manage collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete collection'));
    await tester.pumpAndSettle();
    library.emitCollectionError();
    await _flush(tester);
    library.emitCollections([_collection('portrait', 'External edit')]);
    await _flush(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(library.deleteCalls, 0);
    expect(find.text('External edit'), findsOneWidget);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('The change could not be saved. Try again.')), findsOneWidget);
  });

  testWidgets('collection dialogs pass the opened identity to the writer',
      (tester) async {
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);
    final opened = _collection('portrait', 'Original');
    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit(const []);
    library.emitCollections([opened]);
    await _flush(tester);
    await tester.tap(find.text('Manage collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Rename collection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Renamed');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(library.renameCalls, 1);
    expect(library.renameExpected, same(opened.collection));

    await tester.tap(find.byTooltip('Delete collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(library.deleteCalls, 1);
    expect(library.deleteExpected, same(opened.collection));
  });

  testWidgets('disables collection submission while its write is pending', (
    tester,
  ) async {
    final library = _FakeLibraryRepository();
    final catalog = _FakeCatalogRepository();
    addTearDown(library.dispose);
    library.collectionWrite = Completer<void>();

    await _pumpLibrary(tester, library: library, catalog: catalog);
    library.emit(const []);
    await _flush(tester);
    await tester.tap(find.text('Manage collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New collection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Street');
    await tester.tap(find.text('Save').last);
    await tester.pump();

    final submit = tester.widget<FilledButton>(find.byType(FilledButton).last);
    expect(submit.onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    expect(library.collectionWriteCalls, 1);

    library.collectionWrite!.complete();
    await tester.pumpAndSettle();
  });
}

Future<void> _pumpLibrary(
  WidgetTester tester, {
  required _FakeLibraryRepository library,
  required _FakeCatalogRepository catalog,
  Locale locale = const Locale('en'),
  TextScaler textScaler = TextScaler.noScaling,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  final router = GoRouter(
    initialLocation: '/library',
    routes: [
      GoRoute(
        path: '/library',
        builder: (context, state) => const Scaffold(body: LibraryPage()),
      ),
      GoRoute(
        path: '/library/content/:contentId',
        name: AppRoutes.libraryContentName,
        builder: (context, state) =>
            Text('detail:${state.pathParameters['contentId']}'),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MaterialApp.router(
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: CatalogScope(
          repository: catalog,
          child: LibraryScope(repository: library, child: child!),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _flush(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

SavedItem _saved(
  String contentId,
  int order, {
  String? note,
  String? collectionId,
  SavedItemStatus status = SavedItemStatus.toTry,
}) => SavedItem(
  id: 'saved-$contentId',
  contentId: contentId,
  note: note,
  collectionId: collectionId,
  status: status,
  savedAtUtc: DateTime.utc(2026, 1, order),
  updatedAtUtc: DateTime.utc(2026, 1, order),
);

CollectionWithCount _collection(String id, String name) => CollectionWithCount(
  collection: Collection(
    id: id,
    name: name,
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
  ),
  savedItemCount: 1,
);

LocalizedContent _content(String id, LocaleCode locale) => LocalizedContent(
  item: ContentItem(
    id: id,
    type: ContentType.tip,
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
    id: '$id-${locale.value}',
    contentId: id,
    locale: locale,
    title: locale.language == 'it' ? 'Titolo $id' : 'Title $id',
    summary: locale.language == 'it' ? 'Sommario $id' : 'Summary $id',
    body: 'Body $id',
    status: TranslationStatus.published,
    method: TranslationMethod.human,
    sourceVersion: 1,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  ),
  tags: const [],
);

class _FakeCatalogRepository implements CatalogRepository {
  int failuresRemaining = 0;
  final unavailableIds = <String>{};
  Completer<void>? pendingRead;

  @override
  Future<LocalizedContent?> getPublishedById(
    String id, {
    required LocaleCode locale,
  }) async {
    final read = pendingRead;
    if (read != null) await read.future;
    if (failuresRemaining > 0) {
      failuresRemaining -= 1;
      throw StateError('catalog failed');
    }
    return unavailableIds.contains(id) ? null : _content(id, locale);
  }

  @override
  Future<CatalogDetail?> getPublishedDetailById(
    String id, {
    required LocaleCode locale,
  }) async => null;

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
  Stream<List<LocalizedContent>> watchPublished({
    required LocaleCode locale,
    CatalogFilter filter = const CatalogFilter(),
  }) => const Stream.empty();
}

class _FakeLibraryRepository implements LibraryRepository {
  final _savedItems = StreamController<List<SavedItem>>.broadcast(sync: true);
  int collectionListenCount = 0;
  int collectionCancelCount = 0;
  late final _collections = StreamController<List<CollectionWithCount>>.broadcast(
    sync: true,
    onListen: () { collectionListenCount++; },
    onCancel: () { collectionCancelCount++; },
  );
  int detailUpdateCalls = 0;
  SavedItem? detailsExpected;
  bool failDetail = false;
  bool failCollection = false;
  String? lastNote;
  String? lastContentId;
  SavedItemStatus? lastStatus;
  String? lastCollectionId;
  final removedIds = <String>[];
  SavedItem? removeExpected;
  Completer<void>? collectionWrite;
  int collectionWriteCalls = 0;
  int renameCalls = 0;
  int deleteCalls = 0;
  Collection? renameExpected;
  Collection? deleteExpected;

  void emit(List<SavedItem> items) => _savedItems.add(items);
  void emitCollections(List<CollectionWithCount> items) =>
      _collections.add(items);
  void emitCollectionError() => _collections.addError(StateError("collection stream failed"));

  Future<void> dispose() async {
    await _savedItems.close();
    await _collections.close();
  }

  @override
  Stream<List<SavedItem>> watchSavedItems() => _savedItems.stream;

  @override
  Stream<SavedItem?> watchSavedItem(String contentId) => const Stream.empty();

  @override
  Future<List<SavedItem>> getSavedItems({
    SavedItemStatus? status,
    String? collectionId,
  }) async => const [];

  @override
  Future<SavedItem> save(String contentId, {String? collectionId}) =>
      throw UnsupportedError('not used');

  @override
  Future<void> remove(String contentId, {SavedItem? expected}) async {
    removedIds.add(contentId);
    removeExpected = expected;
  }

  @override
  Future<void> assignCollection(String contentId, String? collectionId) async {}

  @override
  Future<Collection> createCollection(String name) async {
    collectionWriteCalls += 1;
    await collectionWrite?.future;
    if (failCollection) throw StateError("collection write failed");
    return Collection(
      id: 'collection',
      name: name,
      createdAtUtc: DateTime.utc(2026),
      updatedAtUtc: DateTime.utc(2026),
    );
  }

  @override
  Future<void> deleteCollection(String id, {Collection? expected}) async {
    deleteCalls++;
    deleteExpected = expected;
  }

  @override
  Future<void> renameCollection(String id, String name, {Collection? expected}) async {
    renameCalls++;
    renameExpected = expected;
  }

  @override
  Future<void> updateDetails(
    String contentId, {
    required String? note,
    required SavedItemStatus status,
    required String? collectionId,
    SavedItem? expected,
  }) async {
    detailUpdateCalls += 1;
    detailsExpected = expected;
    if (failDetail) throw StateError("detail write failed");
    lastNote = note;
    lastContentId = contentId;
    lastStatus = status;
    lastCollectionId = collectionId;
  }

  @override
  Future<void> updateNote(String contentId, String? note) async {}

  @override
  Future<void> updateStatus(String contentId, SavedItemStatus status) async {}

  @override
  Stream<List<CollectionWithCount>> watchCollections() => _collections.stream;
}
