import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../catalog/presentation/content_visual.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/recommendation_engine.dart';

class RecommendationCard extends StatelessWidget {
  const RecommendationCard({required this.recommendation, this.hero = false, super.key});
  final Recommendation recommendation;
  final bool hero;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final reason = recommendation.reasons.isEmpty
        ? l.homeEditorialFallback
        : switch (recommendation.reasons.first) {
            RecommendationReason.interest => l.homeReasonInterest,
            RecommendationReason.goal => l.homeReasonGoal,
            RecommendationReason.level => l.homeReasonLevel,
            RecommendationReason.equipment => l.homeReasonEquipment,
          };
    return Semantics(
      button: true,
      label: recommendation.content.translation.title,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () =>
              context.go('/explore/content/${recommendation.content.item.id}'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ContentVisual(
                item: recommendation.content.item,
                height: hero ? 208 : 116,
              ),
              Padding(
                padding: EdgeInsets.all(hero ? 20 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recommendation.content.translation.title,
                      style: hero
                          ? Theme.of(context).textTheme.titleLarge
                          : Theme.of(context).textTheme.titleMedium,
                      maxLines: hero ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      recommendation.content.translation.summary,
                      maxLines: hero ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          hero
                              ? Icons.auto_awesome_outlined
                              : Icons.adjust_rounded,
                          size: 17,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            reason,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
