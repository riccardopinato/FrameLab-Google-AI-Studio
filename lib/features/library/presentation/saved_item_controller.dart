import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/library_models.dart';
import '../domain/library_repository.dart';

class SavedItemController extends ChangeNotifier {
  SavedItemController(this._repository, this.contentId);

  final LibraryRepository _repository;
  final String contentId;

  StreamSubscription<SavedItem?>? _subscription;
  SavedItem? _savedItem;
  Object? _error;
  bool _hasSnapshot = false;
  bool _isMutating = false;
  bool _disposed = false;
  int _readGeneration = 0;

  SavedItem? get savedItem => _savedItem;
  Object? get error => _error;
  bool get isSaved => _savedItem != null;
  bool get isMutating => _isMutating;
  bool get canToggle => _hasSnapshot && !_isMutating && !_disposed;
  bool get canRetryRead => !_hasSnapshot && _error != null && !_isMutating;

  void start() {
    if (_subscription != null || _disposed) return;
    final generation = ++_readGeneration;
    void readFailure(Object error) {
      if (_disposed || generation != _readGeneration) return;
      _error = error;
      _hasSnapshot = false;
      _notify();
    }

    try {
      _subscription = _repository
          .watchSavedItem(contentId)
          .listen(
            (item) {
              if (_disposed || generation != _readGeneration) return;
              _savedItem = item;
              _error = null;
              _hasSnapshot = true;
              _notify();
            },
            onError: (Object error, StackTrace stackTrace) {
              readFailure(error);
            },
            // A completed watch is not an authoritative snapshot anymore.
            // Retain the last label, but block writes until a fresh watch
            // emits a value (including an actual null for an unsaved item).
            onDone: () {
              readFailure(StateError('Saved item watch ended'));
            },
          );
    } catch (error) {
      readFailure(error);
    }
  }

  void retryRead() {
    if (!canRetryRead || _disposed) return;
    ++_readGeneration;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _error = null;
    _notify();
    start();
  }

  Future<void> toggle() async {
    if (!canToggle) return;
    final expected = _savedItem;
    _isMutating = true;
    _error = null;
    _notify();
    try {
      if (expected == null) {
        await _repository.save(contentId);
      } else {
        await _repository.remove(contentId, expected: expected);
      }
    } catch (error) {
      _error = error;
    } finally {
      _isMutating = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_readGeneration;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
