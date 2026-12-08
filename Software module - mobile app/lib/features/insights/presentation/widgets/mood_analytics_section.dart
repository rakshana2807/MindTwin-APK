import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../../domain/mood_analytics_summary.dart';
import 'mood_distribution_chart.dart';
import 'mood_history_timeline.dart';
import 'stress_trend_chart.dart';

class MoodAnalyticsSection extends ConsumerWidget {
  const MoodAnalyticsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedRange = ref.watch(moodAnalyticsRangeProvider);
    final summary = ref.watch(moodAnalyticsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      key: const Key('mood_analytics_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Text(
              'Mood Analytics',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color:
                    isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            Text(
              '${summary.filteredEntries.length} check-in${summary.filteredEntries.length == 1 ? '' : 's'} • ${selectedRange.label}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Date Range Filter Pills
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.secondaryLight,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: MoodAnalyticsRange.values.map((range) {
              final isSelected = selectedRange == range;
              return Expanded(
                child: GestureDetector(
                  key: Key('mood_filter_${range.name}'),
                  onTap: () {
                    ref.read(moodAnalyticsRangeProvider.notifier).state = range;
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark ? AppColors.darkSurface : Colors.white)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: isSelected ? AppColors.softShadow : const [],
                    ),
                    child: Text(
                      range.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w600,
                        color: isSelected
                            ? AppColors.primary
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (!summary.hasFilteredMoods)
          WellnessCard(
            key: const Key('mood_analytics_empty_state'),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.mood_rounded,
                    color: AppColors.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  summary.hasAnyRecordedMoods
                      ? 'No check-ins in ${selectedRange.label}'
                      : 'No mood check-ins recorded yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  summary.hasAnyRecordedMoods
                      ? 'Switch the filter to Last 30 days or All time, or log a fresh check-in today.'
                      : 'Log your first mood check-in to unlock mood distribution, daily history, and stress trends.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => context.push('/mood-checkin'),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Log Mood Check-in'),
                ),
              ],
            ),
          )
        else ...[
          MoodDistributionChartCard(summary: summary),
          const SizedBox(height: 14),
          MoodHistoryTimelineCard(summary: summary),
          const SizedBox(height: 14),
          StressTrendChartCard(summary: summary),
        ],
      ],
    );
  }
}
