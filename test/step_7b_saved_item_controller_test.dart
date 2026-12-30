import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/features/library/domain/library_models.dart';
import 'package:framelab/features/library/domain/library_repository.dart';
import 'package:framelab/features/library/presentation/saved_item_controller.dart';

void main() {
  test(
    'follows the stream and chooses save or remove from current state',
    () async {
      final repository = _FakeLibraryRepository();
      final controller = SavedItemController(repository, 'content')..start();
      addTearDown(() async {
        controller.dispose();
        await repository.dispose();
      });

      repository.emit(null);
      expect(controller.isSaved, isFalse);
      expect(controller.canToggle, isTrue);

      await controller.toggle();
      expect(repository.saveCalls, 1);
      expect(repository.removeCalls, 0);

      repository.emit(_savedItem());
      expect(controller.isSaved, isTrue);
      await controller.toggle();
      expect(repository.saveCalls, 1);
      expect(repository.removeCalls, 1);
    },
  );

  test('prevents concurrent mutations while an operation is pending', () async {
    final repository = _FakeLibraryRepository();
    final controller = SavedItemController(repository, 'content')..start();
    addTearDown(() async {
      controller.dispose();
      await repository.dispose();
    });
    final pending = Completer<SavedItem>();
    repository.pendingSave = pending;
    repository.emit(null);

    final first = controller.toggle();
    final duplicate = controller.toggle();

    expect(controller.isMutating, isTrue);
    expect(controller.canToggle, isFalse);
    expect(repository.saveCalls, 1);

    pending.complete(_savedItem());
    await Future.wait([first, duplicate]);
    expect(controller.isMutating, isFalse);
    expect(repository.saveCalls, 1);
  });

  test(
    'preserves the streamed state after errors and remains retryable',
    () async {
      final repository = _FakeLibraryRepository()..removeFailuresRemaining = 1;
      final controller = SavedItemController(repository, 'content')..start();
      addTearDown(() async {
        controller.dispose();
        await repository.dispose();
      });
      repository.emit(_savedItem());

      await controller.toggle();

      expect(repository.removeCalls, 1);
      expect(controller.error, isA<StateError>());
      expect(controller.isSaved, isTrue);
      expect(controller.canToggle, isTrue);

      await controller.toggle();
      repository.emit(null);

      expect(repository.removeCalls, 2);
      expect(controller.error, isNull);
      expect(controller.isSaved, isFalse);
    },
  );
  test('ended watch before first snapshot offers read retry', () async {
    final repository = _FakeLibraryRepository();
    final controller = SavedItemController(repository, 'content')..start();
    addTearDown(() async {
      controller.dispose();
      await repository.dispose();
    });

    await repository.endWatch();
    expect(controller.canToggle, isFalse);
    expect(controller.canRetryRead, isTrue);
    await controller.toggle();
    expect(repository.saveCalls, 0);

    await controller.retryRead();
    expect(controller.canToggle, isFalse);
    repository.emit(null);
    expect(controller.canToggle, isTrue);
    expect(controller.error, isNull);
  });

  test('ended watch invalidates saved snapshot until fresh data', () async {
    final repository = _FakeLibraryRepository();
    final controller = SavedItemController(repository, 'content')..start();
    addTearDown(() async {
      controller.dispose();
      await repository.dispose();
    });

    repository.emit(_savedItem());
    expect(controller.canToggle, isTrue);
    await repository.endWatch();
    expect(controller.isSaved, isTrue);
    expect(controller.canToggle, isFalse);
    expect(controller.canRetryRead, isTrue);
    await controller.toggle();
    expect(repository.removeCalls, 0);

    await controller.retryRead();
    expect(controller.canToggle, isFalse);
    repository.emit(null);
    expect(controller.isSaved, isFalse);
    expect(controller.canToggle, isTrue);
  });

  test('watch error followed by completion remains retryable', () async {
    final repository = _FakeLibraryRepository();
    final controller = SavedItemController(repository, 'content')..start();
    addTearDown(() async {
      controller.dispose();
      await repository.dispose();
    });

    repository.emit(_savedItem());
    repository.emitError();
    expect(controller.canToggle, isFalse);
    await repository.endWatch();
    expect(controller.isSaved, isTrue);
    expect(controller.canRetryRead, isTrue);

    await controller.retryRead();
    repository.emit(_savedItem());
    expect(controller.error, isNull);
    expect(controller.canToggle, isTrue);
  });

  test('synchronous watch initialization failure permits retry', () async {
    final repository = _FakeLibraryRepository()..failWatchOnce = true;
    final controller = SavedItemController(repository, 'content')..start();
    addTearDown(() async {
      controller.dispose();
      await repository.dispose();
    });

    expect(controller.canRetryRead, isTrue);
    expect(controller.canToggle, isFalse);
    await controller.retryRead();
    expect(controller.canToggle, isFalse);
    repository.emit(_savedItem());
    expect(controller.error, isNull);
    expect(controller.canToggle, isTrue);
  });

  test(
    'retry waits for cancellation, rejects overlap and needs a fresh snapshot',
    () async {
      final cleanup = Completer<void>();
      final initial = StreamController<SavedItem?>(
        sync: true,
        onCancel: () => cleanup.future,
      );
      final repository = _FakeLibraryRepository()..nextWatch = initial.stream;
      final controller = SavedItemController(repository, 'content')..start();
      addTearDown(() async {
        if (!cleanup.isCompleted) cleanup.complete();
        controller.dispose();
        await initial.close();
        await repository.dispose();
      });
      initial.add(_savedItem());
      initial.addError(StateError('watch failed'));
      final retry = controller.retryRead();
      expect(controller.isSaved, isTrue);
      expect(controller.error, isA<StateError>());
      expect(controller.canToggle, isFalse);
      expect(controller.canRetryRead, isFalse);
      await controller.retryRead();
      expect(repository.watchCalls, 1);
      cleanup.complete();
      await retry;
      expect(repository.watchCalls, 2);
      expect(controller.canToggle, isFalse);
      expect(controller.error, isA<StateError>());
      repository.emit(null);
      expect(controller.error, isNull);
      expect(controller.canToggle, isTrue);
      expect(controller.isSaved, isFalse);
    },
  );

  test(
    'failed cancellation remains retryable without replacing the watch',
    () async {
      final initial = StreamController<SavedItem?>(
        sync: true,
        onCancel: () async {
          throw StateError('cancel failed');
        },
      );
      final repository = _FakeLibraryRepository()..nextWatch = initial.stream;
      final controller = SavedItemController(repository, 'content')..start();
      addTearDown(() async {
        controller.dispose();
        await initial.close();
        await repository.dispose();
      });
      initial.add(_savedItem());
      initial.addError(StateError('watch failed'));
      await controller.retryRead();
      expect(repository.watchCalls, 1);
      expect(controller.isSaved, isTrue);
      expect(controller.canToggle, isFalse);
      expect(controller.canRetryRead, isTrue);
      expect(controller.error.toString(), contains('cancel failed'));
      await controller.retryRead();
      expect(repository.watchCalls, 2);
      expect(controller.canToggle, isFalse);
      repository.emit(null);
      expect(controller.error, isNull);
      expect(controller.canToggle, isTrue);
      expect(controller.isSaved, isFalse);
    },
  );

  test('dispose handles an asynchronous cancellation failure', () async {
    final cleanup = Completer<void>();
    final initial = StreamController<SavedItem?>(
      sync: true,
      onCancel: () => cleanup.future,
    );
    final repository = _FakeLibraryRepository()..nextWatch = initial.stream;
    final controller = SavedItemController(repository, 'content')..start();
    initial.add(_savedItem());
    controller.dispose();
    cleanup.completeError(StateError('cleanup failed'));
    // Drain error propagation. An unhandled cancellation error fails this
    // test in the Flutter test zone; no replacement watch is allowed.
    await Future<void>.delayed(Duration.zero);
    expect(repository.watchCalls, 1);
    await initial.close();
    await repository.dispose();
  });
}

SavedItem _savedItem() => SavedItem(
  id: 'saved-content',
  contentId: 'content',
  savedAtUtc: DateTime.utc(2026),
  updatedAtUtc: DateTime.utc(2026),
);

class _FakeLibraryRepository implements LibraryRepository {
  var _savedItem = StreamController<SavedItem?>.broadcast(sync: true);
  bool failWatchOnce = false;
  Stream<SavedItem?>? nextWatch;
  int watchCalls = 0;

  Future<void> endWatch() async {
    final old = _savedItem;
    _savedItem = StreamController<SavedItem?>.broadcast(sync: true);
    await old.close();
  }

  int saveCalls = 0;
  int removeCalls = 0;
  int removeFailuresRemaining = 0;
  Completer<SavedItem>? pendingSave;

  void emit(SavedItem? item) => _savedItem.add(item);
  void emitError() => _savedItem.addError(StateError('watch failed'));

  Future<void> dispose() => _savedItem.close();

  @override
  Stream<SavedItem?> watchSavedItem(String contentId) {
    watchCalls += 1;
    final replacement = nextWatch;
    nextWatch = null;
    if (replacement != null) return replacement;
    if (failWatchOnce) {
      failWatchOnce = false;
      throw StateError('watch initialization failed');
    }
    return _savedItem.stream;
  }

  @override
  Future<SavedItem> save(String contentId, {String? collectionId}) async {
    saveCalls += 1;
    final pending = pendingSave;
    return pending == null ? _savedItemValue(contentId) : pending.future;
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
    if (removeFailuresRemaining > 0) {
      removeFailuresRemaining -= 1;
      throw StateError('remove failed');
    }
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
  Future<void> renameCollection(
    String id,
    String name, {
    Collection? expected,
  }) async {}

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
