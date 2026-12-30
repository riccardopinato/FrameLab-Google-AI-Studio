import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/app/frame_lab_app.dart';
import 'package:framelab/app/router/app_router.dart';
import 'package:framelab/app/router/app_routes.dart';
import 'package:framelab/app/router/frame_lab_shell.dart';
import 'package:framelab/core/database/app_database.dart';
import 'package:framelab/features/catalog/presentation/catalog_detail_page.dart';
import 'package:framelab/features/editorial/data/bundled_catalog_bootstrap.dart';
import 'package:framelab/features/library/data/drift_library_repository.dart';
import 'package:framelab/features/library/domain/library_models.dart';
import 'package:framelab/features/profile/data/drift_profile_repository.dart';
import 'package:integration_test/integration_test.dart';

const _useAndroidAppStorage = bool.fromEnvironment(
  'FRAMELAB_QA_ANDROID_APP_STORAGE',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerStep8bAppUiJourney();
}

void registerStep8bAppUiJourney() {
  testWidgets('critical user journey survives a complete app reconstruction', (
    tester,
  ) async {
    if (_useAndroidAppStorage && !Platform.isAndroid) {
      throw StateError('The production storage probe requires Android.');
    }
    // Only the existing disposable Android QA job opts in. Keep developer
    // and host runs on their temporary fixtures; never clear app user data.
    final directory = _useAndroidAppStorage
        ? null
        : (await tester.runAsync(
            () => Directory.systemTemp.createTemp('framelab-ui-'),
          ))!;
    AppDatabase openDatabase() => directory == null
        ? AppDatabase()
        : AppDatabase(
            NativeDatabase(File('${directory.path}/framelab.sqlite')),
          );
    addTearDown(() async {
      appRouter.go('/home');
      if (directory != null && await directory.exists()) {
        await directory.delete(recursive: true);
      }
    });
    appRouter.go('/home');

    var database = openDatabase();
    String? productionDbPath;
    if (_useAndroidAppStorage) {
      productionDbPath = (await tester.runAsync(
        () => _assertAndroidProductionStorage(database),
      ))!;
    }
    await tester.runAsync(() => BundledCatalogBootstrap(database).install());
    await tester.pumpWidget(FrameLabApp(database: database));

    // Onboarding and bootstrap are exercised through the real app tree.
    await _pumpUntilFound(tester, find.text('Set up your photography profile'));
    final privacyEntry = find.byKey(const ValueKey('profile-privacy-info'));
    await _tapVisible(tester, privacyEntry);
    final privacyDialog = find.byKey(const ValueKey('profile-privacy-dialog'));
    await _pumpUntilFound(tester, privacyDialog);
    expect(
      find.descendant(
        of: privacyDialog,
        matching: find.textContaining('Android may back up or transfer app data'),
      ),
      findsOneWidget,
    );
    await _tapVisible(tester, find.byKey(const ValueKey('profile-privacy-close')));
    await _pumpTransition(tester);
    expect(privacyDialog, findsNothing);
    await _tapVisible(tester, find.text('Save preferences'));
    await _pumpUntilFound(tester, find.text('Your photography, at your pace'));

    // The Ideas destination must generate a real, local ranked selection.
    // Filter to the bundled challenge and open its actual catalog detail.
    await tester.tap(find.text('Ideas').last);
    await _pumpUntilFound(tester, find.byKey(const ValueKey('ideas-list')));
    final challengeChip = find.widgetWithText(FilterChip, 'Challenge');
    await _tapVisible(tester, challengeChip);
    expect(find.text('Ideas are coming soon'), findsNothing);
    final ideaCard = find.byKey(const ValueKey(
      'ideas-content-editorial-exposure-lock-repeatable-comparison',
    ));
    final ideaTitle = find.descendant(
      of: ideaCard,
      matching: find.text('Lock exposure and compare changing compositions'),
    );
    final ideasScrollable = find.descendant(
      of: find.byKey(const ValueKey('ideas-list')),
      matching: find.byType(Scrollable),
    ).first;
    await tester.pump();
    if (ideaTitle.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        ideaTitle,
        120,
        scrollable: ideasScrollable,
        maxScrolls: 12,
      );
    }
    await _pumpUntilFound(tester, ideaTitle);
    // Tap the real card title, not a possibly clipped card center. Check
    // pointer hitability so an off-screen target fails before navigation.
    await Scrollable.ensureVisible(tester.element(ideaTitle), alignment: 0.5);
    await tester.pump();
    expect(ideaTitle.hitTestable(), findsOneWidget);
    await tester.tap(ideaTitle.hitTestable());
    await _pumpUntilFound(tester, find.text('Content detail'));
    await _pumpUntilFound(
      tester,
      find.text('Lock exposure and compare changing compositions'),
      detailDiagnostic: true,
    );
    await _pumpUntilFound(
      tester,
      find.text('Available offline'),
      detailDiagnostic: true,
    );
    await _tapVisible(tester, find.byTooltip('Back to catalog'));
    await _pumpUntilFound(tester, find.text('Explore catalog'));

    // Real shell navigation, catalog, detail route, and local save toggle.
    await tester.tap(find.text('Explore').last);
    await _pumpUntilFound(tester, find.text('Explore catalog'));
    await _pumpUntilFound(tester, find.text('Align the focus plane in macro'));
    // Search resets the visible catalog immediately, even while the SQLite
    // query is debounced. Stale cards must not remain actionable.
    final catalogSearch = find.descendant(
      of: find.byKey(const ValueKey('catalog-scroll')),
      matching: find.byType(TextField),
    );
    await _pumpUntilFound(tester, catalogSearch);
    expect(catalogSearch, findsOneWidget);
    await tester.enterText(catalogSearch, 'zzframelabnomatchzz');
    await tester.pump();
    expect(tester.widget<TextField>(catalogSearch).controller!.text,
        'zzframelabnomatchzz');
    expect(find.text('Align the focus plane in macro'), findsNothing,
        reason: 'Obsolete catalog results stayed visible after a query change');
    await _dismissKeyboard(tester);
    await _pumpUntilFound(tester, find.text('No search results'));
    await _tapVisible(tester, find.byTooltip('Clear search'));
    await _pumpUntilFound(tester, find.text('Align the focus plane in macro'));
    expect(tester.widget<TextField>(catalogSearch).controller!.text, isEmpty);
    await _tapVisible(
      tester,
      find.bySemanticsLabel('Open Align the focus plane in macro').first,
    );
    await _pumpUntilFound(tester, find.text('Content detail'));
    // The title exists during background Drift hydration, before its body.
    // Wait for this exact offline label and the enabled save control.
    final offlineBadge = find.text('Available offline');
    await _pumpUntilFound(tester, offlineBadge, detailDiagnostic: true);
    expect(offlineBadge, findsWidgets);
    final enabledSave = find.byWidgetPredicate(
      (widget) =>
          widget is OutlinedButton &&
          widget.key == const ValueKey('catalog-detail-save-toggle') &&
          widget.onPressed != null,
      description: 'enabled catalog detail save toggle',
    );
    await _pumpUntilFound(tester, enabledSave, detailDiagnostic: true);
    await _tapVisible(tester, enabledSave);
    await _pumpUntilFound(tester, find.text('Saved'));

    // Explore keeps its existing back destination and shell selection.
    // Wait for the save re-render before using the actual tappable AppBar
    // action. The prior card tap may also have scrolled the catalog header
    // outside the viewport, so confirm the active catalog before returning
    // its scrollable to the top to verify the localized heading.
    await _pumpTransition(tester);
    final exploreBack = find.byTooltip('Back to catalog');
    expect(exploreBack.hitTestable(), findsOneWidget);
    final detailPage = find.byType(CatalogDetailPage);
    final backOwner = find.ancestor(
      of: exploreBack.hitTestable(), matching: detailPage,
    );
    expect(backOwner, findsOneWidget);
    final outgoingRoute = ModalRoute.of(tester.element(backOwner))!;
    final outgoingAnimation = outgoingRoute.animation;
    void traceExploreBack(String phase) {
      final configuration = appRouter.routerDelegate.currentConfiguration;
      final activeState = appRouter.state;
      final navigator = outgoingRoute.navigator;
      debugPrint('STEP8B Explore back $phase uri=${configuration.uri} '
          'topUri=${activeState.uri} current=${outgoingRoute.isCurrent} '
          'navigatorAttached=${navigator != null} canPop=${navigator?.canPop()} '
          'internal=${navigator == null ? null : outgoingRoute.willHandlePopInternally} '
          'animation=${navigator == null ? null : outgoingAnimation?.status} '
          'value=${navigator == null ? null : outgoingAnimation?.value} '
          'detailPages=${detailPage.evaluate().length}');
    }
    traceExploreBack('before');
    await tester.tap(exploreBack.hitTestable());
    traceExploreBack('after tap before frame');
    // A single pump(duration) produces one frame; the reverse ticker may
    // start there at elapsed zero. Pump actual bounded successive frames.
    for (var frame = 0;
        frame < 40 && (detailPage.evaluate().isNotEmpty ||
            find.text('Content detail').evaluate().isNotEmpty);
        frame++) {
      await _pumpForIo(tester, const Duration(milliseconds: 50));
      if (frame == 0 || frame % 5 == 4 || detailPage.evaluate().isEmpty) {
        traceExploreBack('frame ${frame + 1}');
      }
    }
    traceExploreBack('final');
    expect(tester.widget<FrameLabShell>(find.byType(FrameLabShell))
        .navigationShell.currentIndex, AppDestination.explore.index);
    expect(detailPage, findsNothing);
    expect(find.text('Content detail'), findsNothing);
    final catalog = find.byKey(const ValueKey('catalog-scroll'));
    await _pumpUntilFound(tester, catalog);
    final catalogScrollable = find.descendant(
      of: catalog, matching: find.byType(Scrollable),
    ).first;
    final catalogPosition =
        tester.state<ScrollableState>(catalogScrollable).position;
    catalogPosition.jumpTo(catalogPosition.minScrollExtent);
    await tester.pump();
    await _pumpUntilFound(tester, find.text('Explore catalog'));

    // Archive collection CRUD and the atomic personal-item editor.
    await tester.tap(find.text('Library').last);
    await _pumpUntilFound(tester, find.text('Search saved content and notes'));
    await _pumpUntilFound(tester, find.text('Align the focus plane in macro'));
    await tester.tap(find.text('Manage collections'));
    await _pumpUntilFound(tester, find.text('No collections yet.'));
    await tester.tap(find.text('New collection'));
    await _pumpUntilFound(tester, find.text('Collection name'));
    await tester.enterText(find.byType(TextFormField).last, 'Field practice');
    await tester.tap(find.text('Save').last);
    await _pumpUntilFound(tester, find.text('Field practice'));
    await _pumpTransition(tester);
    await _tapVisible(tester, find.text('Done'));
    await _pumpTransition(tester);

    await tester.tap(find.byTooltip('Edit Align the focus plane in macro'));
    await _pumpUntilFound(tester, find.text('Personal note'));
    await _tapVisible(tester, find.text('To try'));
    await _pumpTransition(tester);
    await tester.tap(find.text('Completed').last);
    await _tapVisible(tester, find.text('No collection'));
    await _pumpTransition(tester);
    await tester.tap(find.text('Field practice').last);
    await tester.enterText(find.byType(TextFormField).last, 'Sunset checklist');
    await tester.tap(find.text('Save').last);
    final archive = find.byKey(const ValueKey('library-list'));
    await _pumpUntilFound(
      tester,
      find.descendant(of: archive, matching: find.text('Sunset checklist')),
    );
    await _pumpTransition(tester);

    // Independently confirm the item is persisted before searching, as well
    // as after reconstruction below. A viewport fix cannot hide archive loss.
    final beforeSearch = (await tester.runAsync(
      () async =>
          (await DriftLibraryRepository(database).getSavedItems()).single,
    ))!;
    expect(beforeSearch.note, 'Sunset checklist');
    expect(beforeSearch.status, SavedItemStatus.completed);
    expect(beforeSearch.collectionId, isNotNull);
    debugPrint(
      'STEP8C: persisted note, status and collection verified before search',
    );

    // Search and both filters are applied and removed via Archive controls.
    final search = find.descendant(
      of: archive,
      matching: find.byType(TextField),
    );
    await _pumpUntilFound(tester, search);
    expect(search, findsOneWidget);
    expect(
      tester.widget<TextField>(search).decoration?.hintText,
      'Search saved content and notes',
    );
    final archiveTitle = find.text('Align the focus plane in macro');
    await tester.enterText(search, 'Sunset');
    await tester.pump();
    expect(
      search,
      findsOneWidget,
      reason: 'Archive search unmounted after input',
    );
    expect(tester.widget<TextField>(search).controller!.text, 'Sunset');
    await _dismissKeyboard(tester);
    await _awaitArchiveTitle(tester, archiveTitle);
    expect(archiveTitle, findsOneWidget);
    await _tapVisible(tester, find.text('All statuses'));
    await _pumpTransition(tester);
    await tester.tap(find.text('Completed').last);
    await _pumpUntilFound(
      tester,
      find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButton<SavedItemStatus?> &&
            widget.value == SavedItemStatus.completed,
        description: 'Completed status filter selected',
      ),
    );
    await _tapVisible(tester, find.text('All collections'));
    await _pumpTransition(tester);
    await tester.tap(find.text('Field practice').last);
    await _pumpUntilFound(
      tester,
      find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButton<String?> &&
            widget.value == beforeSearch.collectionId,
        description: 'Field practice collection filter selected',
      ),
    );
    await _awaitArchiveTitle(tester, archiveTitle);
    expect(archiveTitle, findsOneWidget);
    debugPrint('STEP8C: archive result verified after query and both filters');

    // Same-branch archive detail push/pop must preserve the live library
    // page, including its filtered results and scrolled viewport.
    await _dismissKeyboard(tester);
    await tester.ensureVisible(archiveTitle.first);
    await tester.pump();
    final archiveScrollable = find.descendant(of: archive,
      matching: find.byType(Scrollable)).first;
    final scrollBeforeDetail = tester.state<ScrollableState>(archiveScrollable).position.pixels;
    expect(archiveTitle.first.hitTestable(), findsOneWidget);
    await tester.tap(archiveTitle.first.hitTestable());
    await _pumpUntilFound(tester, find.text('Content detail'));
    await _pumpUntilFound(tester, find.text('Available offline'), detailDiagnostic: true);
    expect(tester.widget<FrameLabShell>(find.byType(FrameLabShell))
        .navigationShell.currentIndex, AppDestination.library.index);
    final archiveDetailPage = find.byType(CatalogDetailPage);
    expect(archiveDetailPage, findsOneWidget);
    final outgoingArchiveRoute = ModalRoute.of(
      tester.element(archiveDetailPage),
    )!;
    await _tapVisible(tester, find.byTooltip('Back'));
    // The archive is already mounted behind the outgoing detail. A single
    // duration pump can start the reverse ticker without finishing it.
    for (
      var frame = 0;
      frame < 40 &&
          (outgoingArchiveRoute.navigator != null ||
              archiveDetailPage.evaluate().isNotEmpty ||
              find.text('Content detail').evaluate().isNotEmpty);
      frame++
    ) {
      await _pumpForIo(tester, const Duration(milliseconds: 50));
    }
    expect(outgoingArchiveRoute.navigator, isNull);
    expect(archiveDetailPage, findsNothing);
    expect(find.text('Content detail'), findsNothing);
    await _pumpUntilFound(tester, archive);
    expect(
      tester
          .widget<FrameLabShell>(find.byType(FrameLabShell))
          .navigationShell
          .currentIndex,
      AppDestination.library.index,
    );
    expect(tester.widget<TextField>(search).controller!.text, 'Sunset');
    expect(find.byWidgetPredicate((w) => w is DropdownButton<SavedItemStatus?> &&
      w.value == SavedItemStatus.completed), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is DropdownButton<String?> &&
      w.value == beforeSearch.collectionId), findsOneWidget);
    expect(tester.state<ScrollableState>(archiveScrollable).position.pixels,
      closeTo(scrollBeforeDetail, 1));
    await _awaitArchiveTitle(tester, archiveTitle);
    expect(archiveTitle, findsOneWidget);
    debugPrint('STEP8B: real router archive round-trip preserved query, filters and viewport');


    // Dropdown selection pops its own route. Wait for it to have given focus
    // back to the archive, then explicitly focus the editable search field.
    // On the device, entering text before this can leave the old query set.
    await _tapVisible(tester, search);
    final editableSearch = find
        .descendant(of: search, matching: find.byType(EditableText))
        .first;
    for (
      var attempt = 0;
      attempt < 20 &&
          !tester.widget<EditableText>(editableSearch).focusNode.hasFocus;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      tester.widget<EditableText>(editableSearch).focusNode.hasFocus,
      isTrue,
    );
    debugPrint('STEP8C: archive search focused after collection menu closed');
    await tester.enterText(search, 'not present');
    await tester.pump();
    expect(tester.widget<TextField>(search).controller!.text, 'not present');
    // On Android the IME and the narrower viewport can leave the result sliver
    // unbuilt below the filter controls. Dismiss input and reveal it as a user
    // would, then keep the original no-match and clear-filter assertions.
    await _dismissKeyboard(tester);
    await _pumpTransition(tester);
    final noResults = find.text('No saved content found');
    if (noResults.evaluate().isEmpty) {
      final archiveViewport = find
          .descendant(
            of: find.byKey(const ValueKey('library-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      final position = tester.state<ScrollableState>(archiveViewport).position;
      expect(position.extentAfter, greaterThan(0));
      debugPrint(
        'STEP8C: empty-state sliver not yet in the Android viewport; '
        'scrollable remaining extent=${position.extentAfter}',
      );
      await tester.scrollUntilVisible(
        noResults,
        120,
        scrollable: archiveViewport,
        maxScrolls: 12,
      );
    }
    await tester.ensureVisible(noResults.first);
    await tester.pump();
    expect(noResults, findsOneWidget);
    debugPrint('STEP8C: rendered no-match state after verified archive read');
    await _tapVisible(tester, find.text('Clear search and filters'));
    await _pumpUntilFound(tester, search);
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    await _pumpUntilFound(tester, find.text('All statuses'));
    await _pumpUntilFound(tester, find.text('All collections'));
    await _awaitArchiveTitle(tester, archiveTitle);

    // Dispose the whole application and rebuild all scopes and repositories
    // against the same persistent SQLite database.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump();
    await tester.runAsync(database.close);
    database = openDatabase();
    if (_useAndroidAppStorage) {
      final reopenedPath = await tester.runAsync(
        () => _assertAndroidProductionStorage(database),
      );
      expect(reopenedPath, productionDbPath);
    }
    final afterReopen = (await tester.runAsync(
      () async =>
          (await DriftLibraryRepository(database).getSavedItems()).single,
    ))!;
    expect(afterReopen.id, beforeSearch.id);
    expect(afterReopen.contentId, beforeSearch.contentId);
    expect(afterReopen.note, beforeSearch.note);
    expect(afterReopen.status, beforeSearch.status);
    expect(afterReopen.collectionId, beforeSearch.collectionId);
    await tester.pumpWidget(FrameLabApp(database: database));
    await _awaitArchiveTitle(tester, archiveTitle);
    final savedNote = find.text('Sunset checklist');
    await _pumpUntilFound(tester, savedNote);
    expect(savedNote, findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);

    // Search again after rebuilding, rather than only confirming the card
    // renders without a query on the reopened database.
    await _pumpUntilFound(tester, search);
    await _tapVisible(tester, search);
    await tester.enterText(search, 'Sunset');
    await tester.pump();
    expect(tester.widget<TextField>(search).controller!.text, 'Sunset');
    await _dismissKeyboard(tester);
    await _awaitArchiveTitle(tester, archiveTitle);
    expect(archiveTitle, findsOneWidget);
    expect(savedNote, findsOneWidget);
    debugPrint(
      'STEP8C: found the same SQLite archive item by note after reopening',
    );

    // Change locale through the real Profile UI and return to the localized
    // Archive. Personal data must remain attached to the conceptual content.
    await tester.tap(find.text('Profile').last);
    await _pumpUntilFound(tester, find.text('Your profile'));
    await _tapVisible(tester, find.text('Choose a language'));
    await _pumpUntilFound(tester, find.text('Language'));
    await tester.tap(find.text('English').last);
    await _pumpTransition(tester);
    await tester.tap(find.text('German').last);
    await _tapVisible(tester, find.text('Save changes'));
    await _pumpUntilFound(tester, find.text('Änderungen speichern'));
    await tester.tap(find.text('Archiv').last);
    await _awaitArchiveTitle(
      tester,
      find.text('Richte die Schärfeebene bei Makros aus'),
    );
    await _pumpUntilFound(tester, savedNote);
    expect(savedNote, findsOneWidget);

    // Direct data reads are limited to final persisted-state assertions.
    final persisted = (await tester.runAsync(
      () async =>
          (await DriftLibraryRepository(database).getSavedItems()).single,
    ))!;
    expect(persisted.note, 'Sunset checklist');
    expect(persisted.status, SavedItemStatus.completed);
    expect(persisted.collectionId, isNotNull);
    expect(
      (await tester.runAsync(
        () => DriftProfileRepository(database).get(),
      ))?.selectedLocale?.value,
      'de',
    );
    expect(database.schemaVersion, 5);
    if (_useAndroidAppStorage) {
      debugPrint(
        'STEP8C: persisted archive and profile reopened at Android app_flutter '
        'storage (no OS backup/restore proof)',
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump();
    await tester.runAsync(database.close);
  });
}

/// Verify the real Drift default path, not just a path_provider reply.
Future<String> _assertAndroidProductionStorage(AppDatabase database) async {
  final rows = await database.customSelect('PRAGMA database_list').get();
  final path = rows
      .singleWhere((row) => row.read<String>('name') == 'main')
      .read<String>('file');
  expect(
    path,
    matches(
      RegExp(
        r'^/data/(?:user/[0-9]+|data)/com[.]framelab[.]framelab/app_flutter/framelab_local[.]sqlite$',
      ),
    ),
    reason: 'Expected the default credential-protected Android documents DB',
  );
  expect(await File(path).exists(), isTrue);
  return path;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder.last);
  await tester.pump();
  await tester.tap(finder.last);
}

Future<void> _dismissKeyboard(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  const quantum = Duration(milliseconds: 50);
  for (
    var attempt = 0;
    attempt < 40 && tester.view.viewInsets.bottom > 0;
    attempt++
  ) {
    await _pumpForIo(tester, quantum);
  }
  expect(tester.view.viewInsets.bottom, 0, reason: 'Archive IME still visible');
  await tester.pump();
}

Future<void> _awaitArchiveTitle(WidgetTester tester, Finder title) async {
  final archive = find.byKey(const ValueKey('library-list'));
  // An absent text widget can mean that the real DB has not produced the
  // result sliver, or that its card is not laid out below the controls yet.
  await _pumpUntilFound(
    tester,
    find.descendant(of: archive, matching: find.byType(SliverList)),
  );
  if (title.evaluate().isEmpty) {
    final scrollable = find
        .descendant(of: archive, matching: find.byType(Scrollable))
        .first;
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.extentAfter, greaterThan(0));
    await tester.scrollUntilVisible(
      title,
      120,
      scrollable: scrollable,
      maxScrolls: 12,
    );
  }
  await _pumpUntilFound(tester, title);
}

Future<void> _pumpForIo(WidgetTester tester, Duration quantum) async {
  if (_useAndroidAppStorage) {
    // The production SQLite executor owns an isolate. Advancing widget
    // time alone does not give that isolate time to return real I/O.
    await tester.runAsync(() => Future<void>.delayed(quantum));
  }
  await tester.pump(quantum);
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  bool detailDiagnostic = false,
}) async {
  const quantum = Duration(milliseconds: 50);
  for (var attempt = 0; attempt < 100 && finder.evaluate().isEmpty; attempt++) {
    await _pumpForIo(tester, quantum);
  }
  final diagnostic = detailDiagnostic && finder.evaluate().isEmpty
      ? 'Detail status: loading=${find.text('Loading content').evaluate().isNotEmpty}, '
            'unavailable=${find.text('Content unavailable').evaluate().isNotEmpty}, '
            'error=${find.text('Detail unavailable').evaluate().isNotEmpty}'
      : null;
  expect(finder, findsWidgets, reason: diagnostic);
}

Future<void> _pumpTransition(WidgetTester tester) async {
  // Material route and menu transitions are finite; a bounded pump avoids
  // waiting on unrelated progress indicators elsewhere in the real app tree.
  await tester.pump(const Duration(milliseconds: 400));
}
