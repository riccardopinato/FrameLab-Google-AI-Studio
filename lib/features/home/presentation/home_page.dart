import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../app/router/app_routes.dart';
import '../../../features/catalog/domain/catalog_models.dart';
import '../../../features/catalog/domain/catalog_repository.dart';
import '../../../features/catalog/presentation/catalog_scope.dart';
import '../../../features/profile/presentation/profile_scope.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/recommendation_engine.dart';
import 'recommendation_card.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  CatalogRepository? _catalogRepository;
  LocaleCode? _catalogLocale;
  Future<List<LocalizedContent>>? _catalog;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repository = CatalogScope.of(context);
    final locale = _locale(context);
    if (!identical(repository, _catalogRepository) || locale != _catalogLocale) {
      _catalogRepository = repository;
      _catalogLocale = locale;
      _catalog = _readCatalog();
    }
  }

  Future<List<LocalizedContent>> _readCatalog() =>
      Future<List<LocalizedContent>>.sync(
        () => _catalogRepository!.getPublished(locale: _catalogLocale!),
      );

  void _retry(Future<List<LocalizedContent>> failed) {
    if (!mounted || !identical(failed, _catalog)) return;
    final next = _readCatalog();
    setState(() {
      _catalog = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final request = _catalog!;
    final profile = ProfileScope.currentProfileOf(context);
    return FutureBuilder<List<LocalizedContent>>(
      future: request,
      builder: (context, snapshot) {
        final l = AppLocalizations.of(context)!;
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            body: Center(
              child: Semantics(
                label: l.homeLoading,
                liveRegion: true,
                child: const CircularProgressIndicator(),
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l.homeError, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => _retry(request),
                        child: Text(l.catalogRetry),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        final content = snapshot.data!;
        final recommendations = const RecommendationEngine().recommend(
          contents: content,
          profile: profile,
          locale: _catalogLocale!,
        );
        final ideas = recommendations.skip(1).take(4).toList();
        final level = recommendations
            .where((r) => r.reasons.contains(RecommendationReason.level))
            .take(3)
            .toList();
        return Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => ListView(
                padding: EdgeInsets.all(c.maxWidth > 700 ? 32 : 16),
                children: [
                  Text(
                    l.homeGreeting,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  if (profile == null || profile.preferredTopics.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(l.homeIncompleteProfile),
                    ),
                  const SizedBox(height: 24),
                  Text(
                    l.homeChosenForYou,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  if (recommendations.isEmpty)
                    Text(
                      content.isEmpty
                          ? l.homeEmptyCatalog
                          : l.homeEditorialFallback,
                    )
                  else
                    _HeroCard(recommendation: recommendations.first),
                  if (ideas.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(
                      l.homeImproveIdeas,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    // Large accessibility text needs unbounded vertical space.
                    if (MediaQuery.textScalerOf(context).scale(1) > 1.3)
                      Column(
                        key: const ValueKey('home-ideas-vertical'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final idea in ideas)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _SmallCard(recommendation: idea),
                            ),
                        ],
                      )
                    else
                      SizedBox(
                        height:
                            304 +
                            120 *
                                (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(
                                  0,
                                  1,
                                ),
                        child: ListView.separated(
                          key: const ValueKey('home-ideas-carousel'),
                          scrollDirection: Axis.horizontal,
                          itemCount: ideas.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (_, i) => SizedBox(
                            width: 250,
                            child: _SmallCard(
                              recommendation: ideas[i],
                            ),
                          ),
                        ),
                      ),
                  ],
                  if (level.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(
                      l.homeForYourLevel,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    ...level.map((r) => _SmallCard(recommendation: r)),
                  ],
                  TextButton(
                    onPressed: () => context.go(AppDestination.explore.path),
                    child: Text(l.homeOpenCatalog),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  LocaleCode _locale(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return LocaleCode(
      locale.countryCode == null
          ? locale.languageCode
          : '${locale.languageCode}-${locale.countryCode}',
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.recommendation});
  final Recommendation recommendation;
  @override
  Widget build(BuildContext context) =>
      RecommendationCard(recommendation: recommendation, hero: true);
}

class _SmallCard extends StatelessWidget {
  const _SmallCard({required this.recommendation});
  final Recommendation recommendation;
  @override
  Widget build(BuildContext context) => RecommendationCard(recommendation: recommendation);
}
