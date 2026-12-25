import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/design/frame_lab_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../catalog/domain/catalog_models.dart';
import '../../catalog/domain/catalog_repository.dart';
import '../../catalog/presentation/catalog_scope.dart';
import '../../profile/domain/profile_repository.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_scope.dart';
import '../domain/recommendation_engine.dart';
import 'recommendation_card.dart';

/// Curated photographic prompts and challenges from the local catalog.
/// The profile is observed while this tab remains mounted in the shell.
class IdeasPage extends StatefulWidget {
  const IdeasPage({super.key});

  @override
  State<IdeasPage> createState() => _IdeasPageState();
}

class _IdeasPageState extends State<IdeasPage> {
  static const _batchSize = 4;
  final _scrollController = ScrollController();
  ProfileRepository? _profileRepository;
  CatalogRepository? _catalogRepository;
  LocaleCode? _locale;
  Stream<UserProfile?>? _profiles;
  Future<List<LocalizedContent>>? _catalog;
  ContentType? _type;
  int _visible = _batchSize;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final profiles = ProfileScope.of(context);
    final catalog = CatalogScope.of(context);
    final locale = LocaleCode(Localizations.localeOf(context).toLanguageTag());
    if (!identical(profiles, _profileRepository)) {
      _profileRepository = profiles;
      _profiles = _watchProfiles(profiles);
      _visible = _batchSize;
    }
    if (!identical(catalog, _catalogRepository) || locale != _locale) {
      _catalogRepository = catalog;
      _locale = locale;
      _catalog = _readCatalog(catalog, locale);
      _visible = _batchSize;
    }
  }

  Stream<UserProfile?> _watchProfiles(ProfileRepository repository) async* {
    yield* repository.watch();
  }

  Future<List<LocalizedContent>> _readCatalog(
    CatalogRepository repository,
    LocaleCode locale,
  ) => Future<List<LocalizedContent>>.sync(
    () => repository.getPublished(locale: locale),
  );

  void _retry() {
    setState(() {
      _profiles = _watchProfiles(_profileRepository!);
      _catalog = _readCatalog(_catalogRepository!, _locale!);
      _visible = _batchSize;
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // Changing the result set must not retain an offset into the old set.
  void _selectType(ContentType? type) {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    setState(() {
      _type = type;
      _visible = _batchSize;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      top: false,
      child: StreamBuilder<UserProfile?>(
        stream: _profiles,
        builder: (context, profile) => FutureBuilder<List<LocalizedContent>>(
          future: _catalog,
          builder: (context, catalog) {
            if (profile.hasError || catalog.hasError) {
              return _message(
                l10n.catalogErrorTitle,
                l10n.catalogErrorDescription,
                retry: true,
              );
            }
            if (profile.connectionState == ConnectionState.waiting ||
                catalog.connectionState != ConnectionState.done) {
              return Center(
                child: Semantics(
                  label: l10n.homeLoading,
                  liveRegion: true,
                  child: const CircularProgressIndicator(),
                ),
              );
            }
            final published = catalog.data ?? const <LocalizedContent>[];
            final recommendations = const RecommendationEngine().recommendIdeas(
              contents: published,
              profile: profile.data,
              locale: _locale!,
              limit: published.length,
            );
            final filtered = recommendations.where(
              (recommendation) =>
                  _type == null || recommendation.content.item.type == _type,
            ).toList();
            return LayoutBuilder(
              builder: (context, constraints) => ListView(
                key: const ValueKey('ideas-list'),
                controller: _scrollController,
                padding: EdgeInsets.all(
                  constraints.maxWidth > 700 ? 32.0 : FrameLabSpacing.medium,
                ),
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.homeImproveIdeas,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: FrameLabSpacing.small),
                  Text(l10n.catalogOfflineAvailable),
                  const SizedBox(height: FrameLabSpacing.medium),
                  Wrap(
                    spacing: FrameLabSpacing.small,
                    runSpacing: FrameLabSpacing.xSmall,
                    children: [
                      _typeChip(ContentType.idea, l10n.catalogTypeIdea),
                      _typeChip(ContentType.challenge, l10n.catalogTypeChallenge),
                    ],
                  ),
                  const SizedBox(height: FrameLabSpacing.medium),
                  if (recommendations.isEmpty) ...[
                    Text(
                      l10n.catalogEmptyTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(l10n.homeEmptyCatalog),
                    TextButton(
                      onPressed: _retry,
                      child: Text(l10n.catalogRetry),
                    ),
                  ] else if (filtered.isEmpty) ...[
                    Text(
                      l10n.catalogNoFilterResultsTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(l10n.catalogNoFilterResultsDescription),
                    TextButton(
                      onPressed: () => _selectType(null),
                      child: Text(l10n.catalogClearFilters),
                    ),
                  ] else ...[
                    for (final recommendation in filtered.take(_visible))
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: FrameLabSpacing.medium,
                        ),
                        child: RecommendationCard(
                          key: ValueKey(
                            'ideas-content-${recommendation.content.item.id}',
                          ),
                          recommendation: recommendation,
                        ),
                      ),
                    if (filtered.length > _visible)
                      OutlinedButton(
                        key: const ValueKey('ideas-more'),
                        onPressed: () => setState(() {
                          _visible += _batchSize;
                        }),
                        child: Text(l10n.catalogLoadMore),
                      ),
                  ],
                  TextButton(
                    onPressed: () => context.go(AppDestination.explore.path),
                    child: Text(l10n.homeOpenCatalog),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _typeChip(ContentType type, String label) => FilterChip(
    label: Text(label),
    selected: _type == type,
    onSelected: (selected) => _selectType(selected ? type : null),
  );

  Widget _message(String title, String description, {required bool retry}) =>
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(FrameLabSpacing.medium),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: FrameLabSpacing.small),
              Text(description, textAlign: TextAlign.center),
              if (retry)
                TextButton(
                  onPressed: _retry,
                  child: Text(AppLocalizations.of(context)!.catalogRetry),
                ),
            ],
          ),
        ),
      );
}
