import '../../catalog/domain/catalog_models.dart';
import '../../profile/domain/user_profile.dart';

/// Pure, offline deterministic Home rules. Weights: topic 40, goal 24, level
/// 18 (exact) or 8 (one easier level), explicit equipment 12, exact locale 4;
/// premium receives a 3-point penalty.
class RecommendationEngine {
  const RecommendationEngine();
  List<Recommendation> recommend({
    required Iterable<LocalizedContent> contents,
    UserProfile? profile,
    required LocaleCode locale,
    int limit = 10,
  }) {
    final unique = <String, Recommendation>{};
    for (final content in contents) {
      if (content.item.editorialStatus != EditorialStatus.published ||
          !content.translation.isPublishable ||
          content.translation.contentId != content.item.id ||
          content.translation.sourceVersion != content.item.version) {
        continue;
      }
      final tags = content.tags.map((tag) => _code(tag.code)).toSet();
      final category = _code(content.item.primaryCategory);
      final reasons = <RecommendationReason>[];
      var score = content.translation.locale == locale ? 4 : 0;
      if (profile != null) {
        if (profile.preferredTopics.any((v) {
          final topic = _topicCode(v);
          return tags.contains(topic) || category == topic;
        })) {
          score += 40;
          reasons.add(RecommendationReason.interest);
        }
        if (profile.learningGoals.any(
          (v) => _matchesGoal(v, content, tags, category),
        )) {
          score += 24;
          reasons.add(RecommendationReason.goal);
        }
        final levelScore = _levelScore(
          profile.skillLevel,
          content.item.difficulty,
        );
        score += levelScore;
        if (levelScore == 18) {
          reasons.add(RecommendationReason.level);
        }
        if ([
          ...profile.cameraBodies,
          ...profile.lenses,
          ...profile.smartphones,
        ].map(_code).where((code) => code.isNotEmpty).any(tags.contains)) {
          // Equipment is an editorial fact, not inferred from generic topics.
          // Current bundled tags do not establish device/lens compatibility.
          score += 12;
          reasons.add(RecommendationReason.equipment);
        }
      }
      if (content.item.premium) score -= 3;
      unique.putIfAbsent(
        content.item.id,
        () => Recommendation(content: content, score: score, reasons: reasons),
      );
    }
    final values = unique.values.toList()
      ..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return byScore != 0
            ? byScore
            : a.content.item.id.compareTo(b.content.item.id);
      });
    return values.take(limit).toList();
  }

  /// Only curated, publishable prompts and practical challenges are ideas.
  /// This is a deterministic ranking, never generated text or a new editorial item.
  List<Recommendation> recommendIdeas({
    required Iterable<LocalizedContent> contents,
    UserProfile? profile,
    required LocaleCode locale,
    int limit = 10,
  }) => recommend(
    contents: contents.where(
      (content) =>
          content.item.type == ContentType.idea ||
          content.item.type == ContentType.challenge,
    ),
    profile: profile,
    locale: locale,
    limit: limit,
  );

  String _code(String value) => value.trim().toLowerCase();

  String _topicCode(String value) {
    final code = _code(value);
    return code == 'street' ? 'urban' : code;
  }

  bool _matchesGoal(
    String value,
    LocalizedContent content,
    Set<String> tags,
    String category,
  ) {
    final goal = _code(value);
    if (goal.isEmpty) return false;
    if (tags.contains(goal) ||
        category == goal ||
        _code(content.item.type.name) == goal) {
      return true;
    }

    // Editing is a subset of the existing workflow taxonomy. These two
    // bundled workflow records explicitly teach editing/selection; a lens
    // cleaning or camera-preflight workflow does not meet that learning
    // goal. Future records can opt in via a direct reviewed editing tag.
    const editingWorkflowIds = {
      'editorial-nondestructive-edit',
      'editorial-selection-pair-compare',
    };
    return goal == 'editing' &&
        (category == 'workflow' || tags.contains('workflow')) &&
        editingWorkflowIds.contains(content.item.id);
  }

  int _levelScore(SkillLevel level, Difficulty difficulty) {
    final difference = level.index - difficulty.index;
    if (difference == 0) return 18;
    // An easier exercise may still be useful, but it does not receive the
    // precise level-match reason or the same score as an exact-level item.
    return difference == 1 ? 8 : 0;
  }
}

enum RecommendationReason { interest, goal, level, equipment }

class Recommendation {
  const Recommendation({
    required this.content,
    required this.score,
    required this.reasons,
  });
  final LocalizedContent content;
  final int score;
  final List<RecommendationReason> reasons;
}
