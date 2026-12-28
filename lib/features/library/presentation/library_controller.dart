import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../catalog/domain/catalog_models.dart';
import '../../catalog/domain/catalog_repository.dart';
import '../domain/library_models.dart';
import '../domain/library_repository.dart';

class LibraryEntry {
  const LibraryEntry({required this.savedItem, required this.content});

  final SavedItem savedItem;
  // A saved item outlives the availability of its published catalog content.
  final LocalizedContent? content;
}

class LibraryController extends ChangeNotifier {
  LibraryController(
    this._libraryRepository,
    this._catalogRepository,
    this._locale,
  );

  final LibraryRepository _libraryRepository;
  final CatalogRepository _catalogRepository;
  LocaleCode _locale;

  StreamSubscription<List<SavedItem>>? _savedSubscription;
  StreamSubscription<List<CollectionWithCount>>? _collectionSubscription;
  List<SavedItem> _savedItems = const [];
  List<LibraryEntry> _allEntries = const [];
  List<CollectionWithCount> _collections = const [];
  bool _hasLoadedCollections = false;
  String _query = '';
  SavedItemStatus? _statusFilter;
  String? _collectionFilter;
  Object? _error;
  Object? _savedStreamError;
  Object? _collectionStreamError;
  Object? _mutationError;
  bool _isLoading = true;
  bool _hasLoaded = false;
  bool _hasSavedSnapshot = false;
  bool _disposed = false;
  bool _collectionBusy = false;
  bool _retryingStreams = false;
  int _requestSerial = 0;
  int _savedWatchGeneration = 0;
  int _collectionWatchGeneration = 0;
  final Set<String> _busyContentIds = {};

  List<LibraryEntry> get entries {
    final normalizedQuery = _query.trim().toLowerCase();
    return List.unmodifiable(
      _allEntries.where((entry) {
        final item = entry.savedItem;
        if (_statusFilter != null && item.status != _statusFilter) return false;
        if (_collectionFilter != null &&
            item.collectionId != _collectionFilter) {
          return false;
        }
        if (normalizedQuery.isEmpty) return true;
        final translation = entry.content?.translation;
        return (translation?.title.toLowerCase().contains(normalizedQuery) ??
                false) ||
            (translation?.summary.toLowerCase().contains(normalizedQuery) ??
                false) ||
            (item.note?.toLowerCase().contains(normalizedQuery) ?? false);
      }),
    );
  }

  List<CollectionWithCount> get collections => _collections;
  String get query => _query;
  SavedItemStatus? get statusFilter => _statusFilter;
  String? get collectionFilter => _collectionFilter;
  Object? get error => _savedStreamError ?? _collectionStreamError ?? _error;
  Object? get mutationError => _mutationError;
  bool get isLoading => _isLoading;
  bool get isRetrying =>
      _retryingStreams ||
      (_isLoading &&
          _savedStreamError == null &&
          _collectionStreamError == null &&
          _error != null);
  bool get canMutate => !_disposed && error == null && !_retryingStreams;
  bool get hasLoaded => _hasLoaded;
  bool get hasSavedItems => _allEntries.isNotEmpty;
  bool get isCollectionBusy => _collectionBusy;
  bool get hasActiveFilters =>
      _query.trim().isNotEmpty ||
      _statusFilter != null ||
      _collectionFilter != null;
  bool isBusy(String contentId) => _busyContentIds.contains(contentId);

  // Compare the unfiltered latest saved stream, not the potentially stale
  // rendered catalog snapshot. Never let a recovered dialog overwrite a row
  // that changed or disappeared while it was open.
  bool isCurrentItem(SavedItem opened) => _savedItems.any((current) =>
      current.id == opened.id && current.contentId == opened.contentId &&
      current.updatedAtUtc == opened.updatedAtUtc &&
      current.note == opened.note && current.status == opened.status &&
      current.collectionId == opened.collectionId);

  bool isCurrentCollection(Collection opened) => _collections.any((value) {
    final current = value.collection;
    return current.id == opened.id && current.name == opened.name &&
        current.createdAtUtc == opened.createdAtUtc &&
        current.updatedAtUtc == opened.updatedAtUtc;
  });

  bool canModifyCollection(Collection opened) => canMutate && !_isLoading &&
      !_collectionBusy && isCurrentCollection(opened);

  void reportStaleCollection() {
    if (_disposed) return;
    _mutationError = StateError('The collection changed while the dialog was open.');
    _notify();
  }

  bool isCurrentCollectionChoice(String? id, SavedItem opened) =>
      id == null || _collections.any((value) => value.collection.id == id) ||
      (!_hasLoadedCollections && id == opened.collectionId);


  void start() {
    if (_disposed) return;
    _subscribeSaved();
    _subscribeCollections();
  }

  void _subscribeSaved() {
    if (_savedSubscription != null || _disposed) return;
    final generation = ++_savedWatchGeneration;
    void readFailure(Object error) {
      if (_disposed || generation != _savedWatchGeneration) return;
      _savedStreamError = error;
      // Do not let a catalog request started before the failure clear it.
      ++_requestSerial;
      _isLoading = false;
      _notify();
    }

    try {
      _savedSubscription = _libraryRepository.watchSavedItems().listen(
        (items) {
          if (_disposed || generation != _savedWatchGeneration) return;
          _savedStreamError = null;
          _hasSavedSnapshot = true;
          _savedItems = List.unmodifiable(items);
          unawaited(_resolve(items));
        },
        onError: (Object error, StackTrace stackTrace) {
          readFailure(error);
        },
        onDone: () {
          readFailure(StateError('Saved items watch ended'));
        },
      );
    } catch (error) {
      readFailure(error);
    }
  }

  void _subscribeCollections() {
    if (_collectionSubscription != null || _disposed) return;
    final generation = ++_collectionWatchGeneration;
    void readFailure(Object error) {
      if (_disposed || generation != _collectionWatchGeneration) return;
      _collectionStreamError = error;
      _notify();
    }

    try {
      _collectionSubscription = _libraryRepository.watchCollections().listen(
        (collections) {
          if (_disposed || generation != _collectionWatchGeneration) return;
          _collectionStreamError = null;
          _collections = List.unmodifiable(collections);
          _hasLoadedCollections = true;
          if (_collectionFilter != null &&
              !_collections.any(
                (entry) => entry.collection.id == _collectionFilter,
              )) {
            _collectionFilter = null;
          }
          _notify();
        },
        onError: (Object error, StackTrace stackTrace) {
          readFailure(error);
        },
        onDone: () {
          readFailure(StateError('Collections watch ended'));
        },
      );
    } catch (error) {
      readFailure(error);
    }
  }

  void setLocale(LocaleCode locale) {
    if (_locale == locale) return;
    _locale = locale;
    // A locale change is not a new archive snapshot or watch recovery.
    if (!_hasSavedSnapshot || _savedStreamError != null) return;
    unawaited(_resolve(_savedItems));
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    _notify();
  }

  void setStatusFilter(SavedItemStatus? value) {
    if (_statusFilter == value) return;
    _statusFilter = value;
    _notify();
  }

  void setCollectionFilter(String? value) {
    if (_collectionFilter == value) return;
    _collectionFilter = value;
    _notify();
  }

  void clearFilters() {
    _query = '';
    _statusFilter = null;
    _collectionFilter = null;
    _notify();
  }

  void clearMutationError() {
    if (_mutationError == null) return;
    _mutationError = null;
    _notify();
  }

  Future<void> retry() async {
    if (_disposed || isRetrying) return;
    // Keep stream failures visible until a fresh emission confirms recovery.
    // Re-resolving cached saved rows cannot prove recovery of either stream.
    final retrySaved = _savedStreamError != null;
    final retryCollections = _collectionStreamError != null;
    _retryingStreams = retrySaved || retryCollections;
    _notify();
    try {
      if (retrySaved) {
        ++_savedWatchGeneration;
        final subscription = _savedSubscription;
        // A canceled subscription cannot be reused, even if its asynchronous
        // resource cleanup fails. Keep the error and retry from a new watch
        // only on the next explicit Retry.
        _savedSubscription = null;
        try {
          await subscription?.cancel();
          if (!_disposed) _subscribeSaved();
        } catch (error) {
          _savedStreamError = error;
        }
      }
      // The collection stream may recover while saved cancellation awaits.
      // Do not tear down that now-authoritative subscription.
      if (retryCollections && _collectionStreamError != null) {
        ++_collectionWatchGeneration;
        final subscription = _collectionSubscription;
        _collectionSubscription = null;
        try {
          await subscription?.cancel();
          if (!_disposed) _subscribeCollections();
        } catch (error) {
          _collectionStreamError = error;
        }
      }
      // An old Retry callback may run after a collection watch recovers,
      // before the saved watch has ever emitted. The empty cache is not an
      // authoritative saved snapshot and must not become a loaded archive.
      if (!retrySaved && !retryCollections && _hasSavedSnapshot) {
        await _resolve(_savedItems);
      }
    } finally {
      _retryingStreams = false;
      _notify();
    }
  }

  Future<bool> updateNote(String contentId, String? note) =>
      _mutate(contentId, () => _libraryRepository.updateNote(contentId, note));

  Future<bool> updateStatus(String contentId, SavedItemStatus status) =>
      _mutate(
        contentId,
        () => _libraryRepository.updateStatus(contentId, status),
      );

  Future<bool> assignCollection(String contentId, String? collectionId) =>
      _mutate(
        contentId,
        () => _libraryRepository.assignCollection(contentId, collectionId),
      );

  Future<bool> updateDetails(
    String contentId, {
    required String? note,
    required SavedItemStatus status,
    required String? collectionId,
    SavedItem? expected,
  }) => _mutate(
    contentId,
    () => _libraryRepository.updateDetails(
      contentId,
      note: note,
      status: status,
      collectionId: collectionId,
      expected: expected,
    ),
  );

  Future<bool> remove(String contentId, {SavedItem? expected}) =>
      _mutate(
        contentId,
        () => _libraryRepository.remove(contentId, expected: expected),
      );

  Future<bool> _mutate(
    String contentId,
    Future<void> Function() operation,
  ) async {
    if (!canMutate || _isLoading || _busyContentIds.contains(contentId)) return false;
    _busyContentIds.add(contentId);
    _mutationError = null;
    _notify();
    try {
      await operation();
      return true;
    } catch (error) {
      _mutationError = error;
      return false;
    } finally {
      _busyContentIds.remove(contentId);
      _notify();
    }
  }

  Future<bool> createCollection(String name) =>
      _collectionMutation(() => _libraryRepository.createCollection(name));

  Future<bool> renameCollection(String id, String name, {Collection? expected}) =>
      _collectionMutation(
        () => _libraryRepository.renameCollection(id, name, expected: expected),
      );

  Future<bool> deleteCollection(String id, {Collection? expected}) =>
      _collectionMutation(
        () => _libraryRepository.deleteCollection(id, expected: expected),
      );

  Future<bool> _collectionMutation(Future<Object?> Function() operation) async {
    if (!canMutate || _collectionBusy) return false;
    _collectionBusy = true;
    _mutationError = null;
    _notify();
    try {
      await operation();
      return true;
    } catch (error) {
      _mutationError = error;
      return false;
    } finally {
      _collectionBusy = false;
      _notify();
    }
  }

  Future<void> _resolve(List<SavedItem> items) async {
    final serial = ++_requestSerial;
    _isLoading = true;
    _notify();
    try {
      final resolved = await Future.wait(
        items.map((savedItem) async {
          final content = await _catalogRepository.getPublishedById(
            savedItem.contentId,
            locale: _locale,
          );
          return LibraryEntry(savedItem: savedItem, content: content);
        }),
      );
      if (serial != _requestSerial) return;
      _error = null;
      _allEntries = List.unmodifiable(resolved);
      _hasLoaded = true;
    } catch (error) {
      if (serial != _requestSerial) return;
      _error = error;
    } finally {
      if (serial == _requestSerial) {
        _isLoading = false;
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_savedWatchGeneration;
    ++_collectionWatchGeneration;
    unawaited(_savedSubscription?.cancel());
    unawaited(_collectionSubscription?.cancel());
    super.dispose();
  }
}
