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
  bool _retryingRead = false;
  bool _disposed = false;
  int _readGeneration = 0;

  SavedItem? get savedItem => _savedItem;
  Object? get error => _error;
  bool get isSaved => _savedItem != null;
  bool get isMutating => _isMutating;
  bool get canToggle => _hasSnapshot && !_isMutating && !_disposed;
  bool get canRetryRead =>
      !_hasSnapshot &&
      _error != null &&
      !_isMutating &&
      !_retryingRead &&
      !_disposed;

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

  Future<void> retryRead() async {
    if (!canRetryRead) return;
    final generation = ++_readGeneration;
    final subscription = _subscription;
    _subscription = null;
    _retryingRead = true;
    // Keep the failure visible until a fresh watch emits. Cancellation may
    // itself fail asynchronously; never start a replacement behind it.
    _notify();
    try {
      await subscription?.cancel();
      if (!_disposed && generation == _readGeneration) start();
    } catch (error) {
      if (!_disposed && generation == _readGeneration) _error = error;
    } finally {
      _retryingRead = false;
      _notify();
    }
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

  // Disposal cannot expose a cleanup failure through a dead controller, but
  // its asynchronous cancellation must not become an uncaught zone error.
  static Future<void> _cancelAfterDispose(
    StreamSubscription<SavedItem?>? subscription,
  ) async {
    try {
      await subscription?.cancel();
    } catch (_) {
      // The generation and disposed guards already reject late callbacks.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    ++_readGeneration;
    final subscription = _subscription;
    _subscription = null;
    unawaited(_cancelAfterDispose(subscription));
    super.dispose();
  }
}
