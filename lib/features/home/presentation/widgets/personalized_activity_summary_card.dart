import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../../../gamification/domain/gamification_models.dart';

/// Displays user-scoped completed practices, mini-game scores, and recent
/// achievement badges on the Home Dashboard.
class PersonalizedActivitySummaryCard extends ConsumerWidget {
  const PersonalizedActivitySummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activities = ref.watch(activityHistoryProvider).value ?? const [];
    final moods = ref.watch(moodEntriesProvider);
    final twin = ref.watch(digitalTwinProvider).value;
    final garden = ref.watch(gardenStateProvider).value;

    final scoredGames = activities.where((r) {
      final score = r.contextSnapshot?['score'];
      return score is num && score > 0;
    }).toList();

    final recentActivities = activities.take(3).toList();
    final badges = computeDynamicBadges(
      moodCount: moods.length,
      streak: twin?.checkinStreak ?? 0,
      activityCount: activities.length,
      gardenWaters: garden?.totalWaterCount ?? 0,
      gardenXP: garden?.lifetimeGardenXP ?? 0,
    );
    final unlockedBadges = badges.where((b) => b.isUnlocked).toList();
    final featuredBadges = unlockedBadges.isNotEmpty
        ? unlockedBadges.take(3).toList()
        : badges.take(2).toList();

    return WellnessCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PROGRESS & SCORES',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Activities, Games & Badges',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : const Color(0xFF24243A),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${activities.length} Completed',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (recentActivities.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : const Color(0xFFE9F2FC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'No completed activities or mini-games yet. Try a practice above to earn +50 XP!',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            )
          else ...[
            ...recentActivities.map((rec) {
              final score = rec.contextSnapshot?['score'] as num?;
              final maxScore = rec.contextSnapshot?['maxScore'] as num? ?? 100;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color:
                      isDark ? AppColors.darkSurface : const Color(0xFFE9F2FC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkDivider
                        : const Color(0xFFCFDFF2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      score != null
                          ? Icons.sports_esports_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rec.activityTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : const Color(0xFF24243A),
                            ),
                          ),
                          Text(
                            DateFormatter.timeAgo(rec.completedAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (score != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withOpacity(0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Score ${score.toInt()}/${maxScore.toInt()}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
            if (scoredGames.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Mini-games played: ${scoredGames.length} • Top score ${scoredGames.map((g) => (g.contextSnapshot?['score'] as num).toInt()).reduce((a, b) => a > b ? a : b)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF059669),
                  ),
                ),
              ),
          ],

          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Recent Achievements (${unlockedBadges.length}/${badges.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => context.go('/insights'),
                child: const Text(
                  'View All →',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: featuredBadges.map((b) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: b.isUnlocked
                      ? const Color(0xFF10B981).withOpacity(0.12)
                      : (isDark
                          ? AppColors.darkSurface
                          : const Color(0xFFF3F4F6)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: b.isUnlocked
                        ? const Color(0xFF10B981).withOpacity(0.4)
                        : (isDark
                            ? AppColors.darkDivider
                            : const Color(0xFFE5E7EB)),
                  ),
                ),
                child: Text(
                  b.isUnlocked
                      ? '🏅 ${b.name}'
                      : '${b.name} (${b.currentProgress}/${b.target})',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: b.isUnlocked
                        ? const Color(0xFF059669)
                        : AppColors.textSecondary,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
