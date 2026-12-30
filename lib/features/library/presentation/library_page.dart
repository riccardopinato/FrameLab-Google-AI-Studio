import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/design/frame_lab_tokens.dart';
import '../../../core/widgets/frame_lab_empty_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../catalog/domain/catalog_models.dart';
import '../../catalog/presentation/catalog_scope.dart';
import '../domain/library_models.dart';
import 'library_controller.dart';
import 'library_scope.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  LibraryController? _controller;
  Object? _libraryRepository;
  Object? _catalogRepository;
  final _searchController = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final libraryRepository = LibraryScope.of(context);
    final catalogRepository = CatalogScope.of(context);
    final locale = _localeOf(context);
    if (_controller == null ||
        _libraryRepository != libraryRepository ||
        _catalogRepository != catalogRepository) {
      _controller?.removeListener(_onChanged);
      _controller?.dispose();
      _libraryRepository = libraryRepository;
      _catalogRepository = catalogRepository;
      _controller =
          LibraryController(libraryRepository, catalogRepository, locale)
            ..addListener(_onChanged)
            ..start();
    } else {
      _controller!.setLocale(locale);
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onChanged);
    _controller?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});

  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = _controller;
    // Keep deferred card actions bound to the identity that was rendered.
    final entries = controller?.entries ?? const <LibraryEntry>[];
    return SafeArea(
      top: false,
      child:
          controller == null
          ? _CenteredStatus(label: l10n.libraryLoading)
          : controller.error != null && !controller.hasLoaded
          ? _LibraryError(onRetry: controller.retry, busy: controller.isRetrying)
          : controller.isLoading && !controller.hasLoaded
          ? _CenteredStatus(label: l10n.libraryLoading)
          : CustomScrollView(
              key: const ValueKey('library-list'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(FrameLabSpacing.medium),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            l10n.navLibrary,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ),
                        const SizedBox(height: FrameLabSpacing.medium),
                        _LibraryControls(
                          controller: controller,
                          searchController: _searchController,
                          onManageCollections: controller.canMutate && !controller.isLoading
                              ? () => _showCollectionManager(context, controller)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
                // Refresh the results without disposing the active search
                // field. Do not expose stale rows while I/O is pending.
                if (controller.error != null)
                  SliverToBoxAdapter(child: _LibraryError(onRetry: controller.retry, busy: controller.isRetrying)),
                if (controller.isLoading && controller.error == null)
                  SliverToBoxAdapter(
                    child: _CenteredStatus(label: l10n.libraryLoading),
                  )
                else if (entries.isEmpty)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 360,
                      child: Padding(
                        padding: const EdgeInsets.all(FrameLabSpacing.medium),
                        child: FrameLabEmptyState(
                          icon: controller.hasSavedItems
                              ? Icons.search_off
                              : Icons.bookmark_outline,
                          title: controller.hasSavedItems
                              ? l10n.libraryNoResultsTitle
                              : l10n.libraryEmptyTitle,
                          description: controller.hasSavedItems
                              ? l10n.libraryNoResultsDescription
                              : l10n.libraryEmptyDescription,
                          action: controller.hasActiveFilters
                              ? TextButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    controller.clearFilters();
                                  },
                                  child: Text(l10n.libraryClearFilters),
                                )
                              : null,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      FrameLabSpacing.medium,
                      0,
                      FrameLabSpacing.medium,
                      FrameLabSpacing.large,
                    ),
                    sliver: SliverList.separated(
                      itemCount: entries.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: FrameLabSpacing.small),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        return _LibraryCard(
                          entry: entry,
                          collectionName: controller.collections
                              .where(
                                (value) => value.collection.id ==
                                    entry.savedItem.collectionId,
                              )
                              .firstOrNull
                              ?.collection
                              .name,
                          busy: controller.isBusy(entry.savedItem.contentId),
                          canOpen: controller.canMutate && !controller.isLoading,
                          onEdit: controller.canMutate && !controller.isLoading
                              ? () {
                                  if (!context.mounted ||
                                      !controller.canMutate ||
                                      controller.isLoading ||
                                      controller.isBusy(
                                        entry.savedItem.contentId,
                                      ) ||
                                      !controller.isCurrentItem(entry.savedItem)) {
                                    return;
                                  }
                                  _showItemEditor(context, controller, entry);
                                }
                              : null,
                        );
                      },
                    ),
                  ),
              ],
            ),
    );
  }

  LocaleCode _localeOf(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return LocaleCode(
      locale.countryCode == null
          ? locale.languageCode
          : '${locale.languageCode}-${locale.countryCode}',
    );
  }
}

class _LibraryControls extends StatelessWidget {
  const _LibraryControls({
    required this.controller,
    required this.searchController,
    required this.onManageCollections,
  });

  final LibraryController controller;
  final TextEditingController searchController;
  final VoidCallback? onManageCollections;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: searchController,
          decoration: InputDecoration(
            hintText: l10n.librarySearchHint,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: controller.query.isEmpty
                ? null
                : IconButton(
                    tooltip: l10n.librarySearchClear,
                    onPressed: () {
                      searchController.clear();
                      controller.setQuery('');
                    },
                    icon: const Icon(Icons.clear),
                  ),
          ),
          onChanged: controller.setQuery,
        ),
        const SizedBox(height: FrameLabSpacing.small),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButton<SavedItemStatus?>(
              isExpanded: true,
              value: controller.statusFilter,
              hint: Text(l10n.libraryAllStatuses),
              onChanged: controller.setStatusFilter,
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(l10n.libraryAllStatuses),
                ),
                for (final status in SavedItemStatus.values)
                  DropdownMenuItem(
                    value: status,
                    child: Text(_statusLabel(l10n, status)),
                  ),
              ],
            ),
            DropdownButton<String?>(
              isExpanded: true,
              value: controller.collectionFilter,
              hint: Text(l10n.libraryAllCollections),
              onChanged: controller.setCollectionFilter,
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(l10n.libraryAllCollections),
                ),
                for (final entry in controller.collections)
                  DropdownMenuItem(
                    value: entry.collection.id,
                    child: Text(entry.collection.name),
                  ),
              ],
            ),
            OutlinedButton.icon(
              onPressed: onManageCollections,
              icon: const Icon(Icons.folder_outlined),
              label: Text(l10n.libraryManageCollections),
            ),
          ],
        ),
      ],
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({
    required this.entry,
    required this.collectionName,
    required this.busy,
    required this.onEdit,
    required this.canOpen,
  });

  final LibraryEntry entry;
  final String? collectionName;
  final bool busy;
  final VoidCallback? onEdit;
  final bool canOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final content = entry.content;
    final title =
        content?.translation.title ?? l10n.libraryContentUnavailableTitle;
    final summary =
        content?.translation.summary ?? l10n.libraryContentUnavailableDescription;
    final semanticsParts = <String>[
      if (content != null && canOpen)
        l10n.libraryCardSemantics(title)
      else ...[
        title,
        summary,
      ],
      '${l10n.libraryStatusLabel}: ${_statusLabel(l10n, entry.savedItem.status)}',
      '${l10n.libraryNoteLabel}: ${entry.savedItem.note ?? l10n.libraryNoNote}',
      if (collectionName != null)
        '${l10n.libraryCollectionLabel}: $collectionName',
    ];
    final contentBody = Semantics(
      button: content != null && canOpen,
      label: semanticsParts.join('. '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: FrameLabSpacing.xSmall),
          Text(
            summary,
            maxLines: content == null ? null : 2,
            overflow: content == null ? null : TextOverflow.ellipsis,
          ),
          const SizedBox(height: FrameLabSpacing.small),
          Chip(label: Text(_statusLabel(l10n, entry.savedItem.status))),
          if (content == null && collectionName != null) ...[
            const SizedBox(height: FrameLabSpacing.xSmall),
            Text('${l10n.libraryCollectionLabel}: $collectionName'),
          ],
          if (entry.savedItem.note case final note?) ...[
            const SizedBox(height: FrameLabSpacing.xSmall),
            Text(note, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(FrameLabSpacing.medium),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: content == null || !canOpen
                  ? contentBody
                  : InkWell(
                      onTap: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        context.pushNamed(AppRoutes.libraryContentName,
                          pathParameters: {'contentId': content.item.id});
                      },
                      child: contentBody,
                    ),
            ),
            const SizedBox(width: FrameLabSpacing.small),
            busy
                ? const SizedBox.square(
                    dimension: 48,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: l10n.libraryEditItem(title),
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                  ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showItemEditor(
  BuildContext context,
  LibraryController controller,
  LibraryEntry entry,
) async {
  final l10n = AppLocalizations.of(context)!;
  final title =
      entry.content?.translation.title ?? l10n.libraryContentUnavailableTitle;
  var note = entry.savedItem.note;
  var status = entry.savedItem.status;
  var collectionId = entry.savedItem.collectionId;
  var saving = false;
  var failed = false;
  bool rowCurrent() => controller.isCurrentItem(entry.savedItem);
  bool choiceCurrent() => controller.isCurrentCollectionChoice(collectionId, entry.savedItem);
  bool canEdit() => controller.canMutate && !controller.isLoading && rowCurrent();
  bool canSave() => canEdit() && choiceCurrent();
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) => AlertDialog(
        title: Text(l10n.libraryEditItem(title)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<SavedItemStatus>(
                initialValue: status,
                decoration: InputDecoration(labelText: l10n.libraryStatusLabel),
                items: [
                  for (final value in SavedItemStatus.values)
                    DropdownMenuItem(
                      value: value,
                      child: Text(_statusLabel(l10n, value)),
                    ),
                ],
                onChanged: saving || !canEdit() ? null : (value) =>
                    setDialogState(() => status = value ?? status),
              ),
              const SizedBox(height: FrameLabSpacing.medium),
              DropdownButtonFormField<String?>(
                initialValue: collectionId,
                decoration: InputDecoration(
                  labelText: l10n.libraryCollectionLabel,
                ),
                items: [
                  DropdownMenuItem(
                    value: null,
                    child: Text(l10n.libraryNoCollection),
                  ),
                  if (collectionId != null && !controller.collections.any((value) => value.collection.id == collectionId))
                    DropdownMenuItem(value: collectionId, enabled: false, child: Text(l10n.libraryContentUnavailableTitle)),
                  for (final value in controller.collections)
                    DropdownMenuItem(
                      value: value.collection.id,
                      child: Text(value.collection.name),
                    ),
                ],
                onChanged: saving || !canEdit() ? null : (value) =>
                    setDialogState(() => collectionId = value),
              ),
              const SizedBox(height: FrameLabSpacing.medium),
              TextFormField(
                initialValue: note,
                enabled: !saving && canEdit(),
                maxLines: 4,
                decoration: InputDecoration(labelText: l10n.libraryNoteLabel),
                onChanged: (value) => note = value,
              ),
            ],
          ),
        ),
        actions: [
          if (!canEdit() || !choiceCurrent())
            Semantics(liveRegion: true, child: Text(l10n.libraryErrorDescription)),
          if (failed) const _MutationFailure(),
          TextButton(
            onPressed: saving || !canEdit() ? null : () async {
              if (saving || !canEdit()) return;
              setDialogState(() { saving = true; failed = false; });
              final confirmed = await _confirm(context, title: l10n.libraryRemoveTitle, message: l10n.libraryRemoveMessage);
              if (!dialogContext.mounted) return;
              if (!confirmed || !canEdit()) { setDialogState(() => saving = false); return; }
              final removed = await controller.remove(
                entry.savedItem.contentId,
                expected: entry.savedItem,
              );
              if (!dialogContext.mounted) return;
              if (removed) { Navigator.pop(dialogContext); }
              else { setDialogState(() { saving = false; failed = true; }); }
            },
            child: Text(l10n.libraryRemoveAction),
          ),
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(dialogContext),
            child: Text(l10n.libraryCancel),
          ),
          FilledButton(
            onPressed: saving || !canSave()
                ? null
                : () async {
                    if (saving || !canSave()) return;
                    setDialogState(() { saving = true; failed = false; });
                    final contentId = entry.savedItem.contentId;
                    final saved = await controller.updateDetails(
                      contentId,
                      note: note,
                      status: status,
                      collectionId: collectionId,
                      expected: entry.savedItem,
                    );
                    if (saved && dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    } else if (dialogContext.mounted) {
                      setDialogState(() { saving = false; failed = true; });
                    }
                  },
            child: Text(l10n.librarySaveChanges),
          ),
        ],
      ),
      ),
    ),
  );
}

Future<void> _showCollectionManager(
  BuildContext context,
  LibraryController controller,
) {
  controller.clearMutationError();
  return showDialog<void>(
  context: context,
  builder: (dialogContext) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context)!;
      return AlertDialog(
        title: Text(l10n.libraryManageCollections),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SizedBox(
            width: 420,
            child: controller.collections.isEmpty
                ? Text(l10n.libraryNoCollections)
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: controller.collections.length,
                    itemBuilder: (context, index) {
                      final value = controller.collections[index];
                      return ListTile(
                        title: Text(value.collection.name),
                        subtitle: Text(
                          l10n.libraryCollectionCount(value.savedItemCount),
                        ),
                        trailing: Wrap(
                          children: [
                            IconButton(
                              tooltip: l10n.libraryRenameCollection,
                              onPressed: !controller.canModifyCollection(value.collection)
                                  ? null
                                  : () {
                                      if (!controller.canModifyCollection(value.collection)) return;
                                      _collectionNameDialog(
                                        context,
                                        controller: controller,
                                        initialName: value.collection.name,
                                        expectedCollection: value.collection,
                                        title: l10n.libraryRenameCollection,
                                        action: (name) => controller.renameCollection(value.collection.id, name, expected: value.collection),
                                      );
                                    },
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: l10n.libraryDeleteCollection,
                              onPressed: !controller.canModifyCollection(value.collection)
                                  ? null
                                  : () async {
                                      if (!controller.canModifyCollection(value.collection)) return;
                                      final confirmed = await _confirm(context,
                                        title: l10n.libraryDeleteCollection,
                                        message: l10n.libraryDeleteCollectionMessage);
                                      if (!confirmed || !dialogContext.mounted) return;
                                      if (!controller.canModifyCollection(value.collection)) {
                                        controller.reportStaleCollection();
                                        return;
                                      }
                                      await controller.deleteCollection(value.collection.id, expected: value.collection);
                                    },
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
        actions: [
          if (controller.mutationError != null) const _MutationFailure(),
          if (controller.isCollectionBusy)
            const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          TextButton.icon(
            onPressed: controller.isCollectionBusy || !controller.canMutate || controller.isLoading
                ? null
                : () => _collectionNameDialog(
                    context,
                    controller: controller,
                    title: l10n.libraryCreateCollection,
                    action: controller.createCollection,
                  ),
            icon: const Icon(Icons.create_new_folder_outlined),
            label: Text(l10n.libraryCreateCollection),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.libraryDone),
          ),
        ],
      );
    },
  ),
);
}

Future<void> _collectionNameDialog(
  BuildContext context, {
  String initialName = '',
  required LibraryController controller,
  Collection? expectedCollection,
  required String title,
  required Future<bool> Function(String name) action,
}) async {
  final l10n = AppLocalizations.of(context)!;
  var name = initialName;
  var saving = false;
  var failed = false;
  bool canSubmit() => controller.canMutate && !controller.isLoading &&
      !controller.isCollectionBusy && (expectedCollection == null ||
      controller.isCurrentCollection(expectedCollection));
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) {
        return AnimatedBuilder(animation: controller, builder: (context, _) => AlertDialog(
          title: Text(title),
          content: TextFormField(
            initialValue: initialName,
            autofocus: true,
            enabled: !saving && canSubmit(),
            decoration: InputDecoration(labelText: l10n.libraryCollectionName),
            onChanged: (value) => name = value,
          ),
          actions: [
            if (!saving && !canSubmit())
              Semantics(liveRegion: true, child: Text(l10n.libraryErrorDescription)),
            if (failed) const _MutationFailure(),
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: Text(l10n.libraryCancel),
            ),
            FilledButton(
              onPressed: saving || !canSubmit()
                  ? null
                  : () async {
                      if (saving || !canSubmit() || name.trim().isEmpty) return;
                      setDialogState(() { saving = true; failed = false; });
                      final saved = await action(name);
                      if (saved && dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      } else if (dialogContext.mounted) {
                        setDialogState(() { saving = false; failed = true; });
                      }
                    },
              child: saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.librarySaveChanges),
            ),
          ],
        ));
      },
    ),
  );
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final l10n = AppLocalizations.of(context)!;
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.libraryCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.libraryConfirm),
            ),
          ],
        ),
      ) ??
      false;
}

String _statusLabel(AppLocalizations l10n, SavedItemStatus status) =>
    switch (status) {
      SavedItemStatus.toTry => l10n.libraryStatusToTry,
      SavedItemStatus.tried => l10n.libraryStatusTried,
      SavedItemStatus.completed => l10n.libraryStatusCompleted,
    };

class _CenteredStatus extends StatelessWidget {
  const _CenteredStatus({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      label: label,
      liveRegion: true,
      child: const CircularProgressIndicator(),
    ),
  );
}

class _MutationFailure extends StatelessWidget {
  const _MutationFailure();
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(AppLocalizations.of(context)!.libraryMutationError,
      style: TextStyle(color: Theme.of(context).colorScheme.error)),
  );
}

class _LibraryError extends StatelessWidget {
  const _LibraryError({required this.onRetry, required this.busy});
  final VoidCallback onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FrameLabSpacing.large),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(liveRegion: true, child: Text(
              l10n.libraryErrorTitle,
              style: Theme.of(context).textTheme.titleLarge,
            )),
            const SizedBox(height: FrameLabSpacing.small),
            Text(l10n.libraryErrorDescription, textAlign: TextAlign.center),
            const SizedBox(height: FrameLabSpacing.medium),
            FilledButton(onPressed: busy ? null : onRetry, child: busy
              ? Row(mainAxisSize: MainAxisSize.min, children: [const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: 8), Text(l10n.catalogRetry)])
              : Text(l10n.catalogRetry)),
          ],
        ),
      ),
    );
  }
}
