import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../providers/app_providers.dart';
import '../../../activities/domain/activity_models.dart';
import '../../../activities/presentation/widgets/activity_modal_sheet.dart';

class RecommendedActivitiesCard extends ConsumerWidget {
  const RecommendedActivitiesCard({super.key});

  void _openActivityModal(
    BuildContext context,
    WidgetRef ref,
    ActivityItem activity,
  ) {
    final currentHistory =
        ref.read(activityHistoryProvider).value ?? const [];
    final stats = ActivityGameStats.fromRecords(activity.id, currentHistory);
    final dailyCapReached =
        HealthyRewardPolicy.isDailyCapReached(currentHistory);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) {
        return ActivityModalSheet(
          activity: activity,
          initialStats: stats,
          isDailyXpCapReached: dailyCapReached,
          onComplete: (record) async {
            final xpEarned = await ref
                .read(activityHistoryProvider.notifier)
                .logCompletion(record);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  xpEarned > 0
                      ? '${activity.title} completed! (+$xpEarned XP earned)'
                      : '${activity.title} completed! (Free Mindful Play)',
                ),
                backgroundColor: const Color(0xFF10B981),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            );
          },
          onClose: () => Navigator.pop(modalCtx),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final twin = ref.watch(digitalTwinProvider).value;
    final history = ref.watch(activityHistoryProvider).value ?? const [];
    final topActivities = ref
        .read(activityRepositoryProvider)
        .getRecommendedActivities(twin, history)
        .take(3)
        .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF18273E), Color(0xFF121E32)]
              : const [Color(0xFFFBFEFF), Color(0xFFEDF5FE)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? const Color(0xFF2F486E).withOpacity(0.55)
              : Colors.white.withOpacity(0.9),
          width: 1.2,
        ),
        boxShadow: isDark ? AppColors.darkSoftShadow : AppColors.softShadow,
      ),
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
                      'PRACTICES',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Recommended Practices',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => context.go('/activities'),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Explore',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    SizedBox(width: 2),
                    Icon(Icons.arrow_forward_rounded,
                        size: 14, color: AppColors.primary),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: topActivities.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final act = topActivities[index];
              return InkWell(
                onTap: () => _openActivityModal(context, ref, act),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : const Color(0xFFE9F2FC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark ? AppColors.darkDivider : const Color(0xFFCFDFF2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.spa_rounded, color: AppColors.primary, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              act.title,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : const Color(0xFF24243A),
                              ),
                            ),
                            Text(
                              '${act.durationMinutes}m • ${act.practiceTypeLabel}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : const Color(0xFF6B7280),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.play_circle_outline_rounded,
                          color: AppColors.primary, size: 22),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

