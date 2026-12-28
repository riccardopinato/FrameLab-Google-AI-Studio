import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../l10n/app_localizations.dart';
import '../l10n/locale_policy.dart';
import '../core/database/app_database.dart'
    hide Collection, SavedItem, UserProfile;
import '../features/catalog/data/drift_catalog_repository.dart';
import '../features/editorial/data/bundled_catalog_bootstrap.dart';
import '../features/catalog/domain/catalog_models.dart';
import '../features/catalog/domain/catalog_repository.dart';
import '../features/catalog/presentation/catalog_scope.dart';
import '../features/library/data/drift_library_repository.dart';
import '../features/library/domain/library_models.dart';
import '../features/library/domain/library_repository.dart';
import '../features/library/presentation/library_scope.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/profile/data/drift_profile_repository.dart';
import '../features/profile/domain/profile_repository.dart';
import '../features/profile/domain/user_profile.dart';
import '../features/profile/presentation/profile_scope.dart';
import 'router/app_router.dart';
import 'theme/frame_lab_theme.dart';

class FrameLabApp extends StatefulWidget {
  const FrameLabApp({
    this.locale,
    this.profileRepository,
    this.database,
    super.key,
  }) : assert(profileRepository == null || database == null);

  final Locale? locale;
  final ProfileRepository? profileRepository;

  /// Optional local database seam for integration tests. Production creates
  /// and owns its database exactly as before.
  final AppDatabase? database;

  @override
  State<FrameLabApp> createState() => _FrameLabAppState();
}

class _FrameLabAppState extends State<FrameLabApp> {
  late final AppDatabase? _database;
  late final ProfileRepository _repository;
  late final CatalogRepository _catalogRepository;
  late final LibraryRepository _libraryRepository;
  late Stream<UserProfile?> _profileStream;
  late final bool _ownsDatabase;

  @override
  void initState() {
    super.initState();
    if (widget.profileRepository == null) {
      final database = widget.database ?? AppDatabase();
      _ownsDatabase = widget.database == null;
      _database = database;
      _repository = DriftProfileRepository(database);
      final driftCatalogRepository = DriftCatalogRepository(database);
      _catalogRepository = BootstrappedCatalogRepository(
        driftCatalogRepository,
        BundledCatalogBootstrap(database).install,
      );
      _libraryRepository = DriftLibraryRepository(database);
    } else {
      _ownsDatabase = false;
      _database = null;
      _repository = widget.profileRepository!;
      _catalogRepository = _EmptyCatalogRepository();
      _libraryRepository = _EmptyLibraryRepository();
    }
    _profileStream = _watchProfile();
  }

  @override
  void dispose() {
    if (_ownsDatabase) unawaited(_database?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileStream = _profileStream;
    return StreamBuilder<UserProfile?>(
      stream: profileStream,
      builder: (context, snapshot) => MaterialApp.router(
        title: 'FrameLab',
        debugShowCheckedModeBanner: false,
        theme: FrameLabTheme.light,
        darkTheme: FrameLabTheme.dark,
        themeMode: ThemeMode.system,
        routerConfig: appRouter,
        locale: _selectedLocale(snapshot.data),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        localeListResolutionCallback: resolveDeviceLocales,
        builder: (context, child) => CatalogScope(
          repository: _catalogRepository,
          child: LibraryScope(
            repository: _libraryRepository,
            child: ProfileScope(
              repository: _repository,
              profile: snapshot.data,
              child: snapshot.connectionState == ConnectionState.waiting
                  ? const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    )
                  : snapshot.hasError
                  ? Scaffold(
                      body: SafeArea(
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  AppLocalizations.of(context)!.homeError,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                FilledButton(
                                  onPressed: () => _retryProfile(profileStream),
                                  child: Text(
                                    AppLocalizations.of(context)!.catalogRetry,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : snapshot.data == null
                  ? OnboardingPage(repository: _repository)
                  : child!,
            ),
          ),
        ),
      ),
    );
  }

  Stream<UserProfile?> _watchProfile() async* {
    yield* _repository.watch();
  }

  void _retryProfile(Stream<UserProfile?> failedStream) {
    // A second callback from the previous error view must not start another read.
    if (!identical(_profileStream, failedStream)) return;
    setState(() {
      _profileStream = _watchProfile();
    });
  }

  Locale? _selectedLocale(UserProfile? profile) {
    if (widget.locale != null) {
      return resolveManualLocale(widget.locale!.toLanguageTag());
    }
    if (profile?.languageMode != LanguageMode.manual) return null;
    return resolveManualLocale(profile!.selectedLocale?.value);
  }
}

class _EmptyLibraryRepository implements LibraryRepository {
  @override
  Future<void> assignCollection(String contentId, String? collectionId) async {}
  @override
  Future<Collection> createCollection(String name) =>
      throw UnsupportedError('Library is unavailable');
  @override
  Future<void> deleteCollection(String id, {Collection? expected}) async {}
  @override
  Future<List<SavedItem>> getSavedItems({
    SavedItemStatus? status,
    String? collectionId,
  }) async => const [];
  @override
  Future<void> remove(String contentId, {SavedItem? expected}) async {
    if (expected != null) {
      throw StateError('Library is unavailable');
    }
  }
  @override
  Future<void> renameCollection(String id, String name, {Collection? expected}) async {}
  @override
  Future<SavedItem> save(String contentId, {String? collectionId}) =>
      throw UnsupportedError('Library is unavailable');
  @override
  Future<void> updateDetails(
    String contentId, {
    required String? note,
    required SavedItemStatus status,
    required String? collectionId,
    SavedItem? expected,
  }) async {
    if (expected != null) {
      throw StateError('Saved item changed before update');
    }
  }

  @override
  Future<void> updateNote(String contentId, String? note) async {}
  @override
  Future<void> updateStatus(String contentId, SavedItemStatus status) async {}
  @override
  Stream<List<CollectionWithCount>> watchCollections() =>
      Stream.value(const []);
  @override
  Stream<SavedItem?> watchSavedItem(String contentId) => Stream.value(null);
  @override
  Stream<List<SavedItem>> watchSavedItems() => Stream.value(const []);
}

class _EmptyCatalogRepository implements CatalogRepository {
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
  Future<CatalogDetail?> getPublishedDetailById(
    String id, {
    required LocaleCode locale,
  }) async => null;

  @override
  Stream<List<LocalizedContent>> watchPublished({
    required LocaleCode locale,
    CatalogFilter filter = const CatalogFilter(),
  }) => const Stream.empty();
}

@visibleForTesting
class BootstrappedCatalogRepository implements CatalogRepository {
  BootstrappedCatalogRepository(
    this._delegate,
    this._installCatalog,
  ) {
    _catalogReady = _startInstall();
  }

  final CatalogRepository _delegate;
  final Future<void> Function() _installCatalog;
  Future<void>? _catalogReady;

  Future<void> _startInstall() {
    final ready = Future<void>.sync(_installCatalog);
    // Startup can fail before there is a consumer (e.g. onboarding).
    // Observe the error immediately without replacing the original future.
    unawaited(ready.then<void>((_) {}, onError: (Object _, StackTrace _) {}));
    return ready;
  }

  Future<void> _ensureCatalogReady() async {
    final ready = _catalogReady ??= _startInstall();
    try {
      await ready;
    } catch (_) {
      // All callers on this attempt see its error. A later request retries;
      // a stale failure must not invalidate a newer shared attempt.
      if (identical(_catalogReady, ready)) _catalogReady = null;
      rethrow;
    }
  }

  Future<T> _afterCatalogReady<T>(Future<T> Function() action) async {
    await _ensureCatalogReady();
    return action();
  }

  @override
  Future<CatalogPage> getPage({
    required LocaleCode locale,
    String query = '',
    CatalogFilter filter = const CatalogFilter(),
    int limit = 20,
    int offset = 0,
  }) => _afterCatalogReady(
    () => _delegate.getPage(
      locale: locale,
      query: query,
      filter: filter,
      limit: limit,
      offset: offset,
    ),
  );

  @override
  Future<List<LocalizedContent>> getPublished({
    required LocaleCode locale,
    CatalogFilter filter = const CatalogFilter(),
  }) => _afterCatalogReady(
    () => _delegate.getPublished(locale: locale, filter: filter),
  );

  @override
  Future<LocalizedContent?> getPublishedById(
    String id, {
    required LocaleCode locale,
  }) =>
      _afterCatalogReady(() => _delegate.getPublishedById(id, locale: locale));

  @override
  Future<CatalogDetail?> getPublishedDetailById(
    String id, {
    required LocaleCode locale,
  }) => _afterCatalogReady(
    () => _delegate.getPublishedDetailById(id, locale: locale),
  );

  @override
  Stream<List<LocalizedContent>> watchPublished({
    required LocaleCode locale,
    CatalogFilter filter = const CatalogFilter(),
  }) async* {
    await _ensureCatalogReady();
    yield* _delegate.watchPublished(locale: locale, filter: filter);
  }
}
