import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../../domain/advanced_wellness_analysis.dart';

class AdvancedAnalysisSection extends ConsumerWidget {
  final String timeframe; // 'Daily', 'Weekly', 'Monthly'

  const AdvancedAnalysisSection({
    super.key,
    required this.timeframe,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analysis = ref.watch(advancedWellnessAnalysisProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      key: const Key('advanced_wellness_analysis_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$timeframe Wellness Analysis',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color:
                    isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.11),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${analysis.unifiedTimeline.length} total check-ins',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (timeframe == 'Daily')
          _DailyAnalysisCard(daily: analysis.daily, isDark: isDark)
        else if (timeframe == 'Weekly') ...[
          _WeeklyAnalysisCard(weekly: analysis.weekly, isDark: isDark),
          const SizedBox(height: 14),
          _PeriodActivityTimelineChartCard(
            title: 'Weekly Check-in & Activity Timeline',
            points: analysis.weekly.dailyTrend,
            isDark: isDark,
          ),
        ] else ...[
          _MonthlyAnalysisCard(monthly: analysis.monthly, isDark: isDark),
          const SizedBox(height: 14),
          _PeriodActivityTimelineChartCard(
            title: 'Monthly Comparison (4-Week Overview)',
            points: analysis.monthly.weeklySegments,
            isDark: isDark,
          ),
        ],

        const SizedBox(height: 14),
        _PersonalizedInsightsCard(
          insights: analysis.personalizedInsights,
          isDark: isDark,
        ),
      ],
    );
  }
}

class _DailyAnalysisCard extends StatelessWidget {
  final DailyWellnessAnalysis daily;
  final bool isDark;

  const _DailyAnalysisCard({
    required this.daily,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return WellnessCard(
      key: const Key('daily_analysis_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _MiniMetricTile(
                label: 'Today Check-ins',
                value: '${daily.checkInCount}',
                isDark: isDark,
              ),
              const SizedBox(width: 8),
              _MiniMetricTile(
                label: 'Top Mood',
                value: daily.mostFrequentMood ?? '--',
                isDark: isDark,
              ),
              const SizedBox(width: 8),
              _MiniMetricTile(
                label: 'Avg Stress',
                value: daily.averageStress != null
                    ? '${daily.averageStress!.toStringAsFixed(1)}/10'
                    : '--',
                isDark: isDark,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            daily.summaryText,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          if (daily.intradayMoodChanges.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Mood Trajectory Today',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color:
                    isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            ...daily.intradayMoodChanges.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 14, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        line,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (daily.completedActivityTitles.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Completed Today: ${daily.completedActivityTitles.join(', ')}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF059669),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeeklyAnalysisCard extends StatelessWidget {
  final WeeklyWellnessAnalysis weekly;
  final bool isDark;

  const _WeeklyAnalysisCard({
    required this.weekly,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return WellnessCard(
      key: const Key('weekly_analysis_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _MiniMetricTile(
                label: 'Consistency',
                value: '${weekly.activeDays}/7 days',
                isDark: isDark,
              ),
              const SizedBox(width: 8),
              _MiniMetricTile(
                label: 'Top Mood',
                value:
                    weekly.topMoods.isNotEmpty ? weekly.topMoods.first : '--',
                isDark: isDark,
              ),
              const SizedBox(width: 8),
              _MiniMetricTile(
                label: 'Activities',
                value: '${weekly.completedActivitiesCount}',
                isDark: isDark,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Week-over-Week Comparison',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  weekly.comparisonSummary,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (weekly.recommendations.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...weekly.recommendations.map(
              (rec) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• ',
                        style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold)),
                    Expanded(
                      child: Text(
                        rec,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MonthlyAnalysisCard extends StatelessWidget {
  final MonthlyWellnessAnalysis monthly;
  final bool isDark;

  const _MonthlyAnalysisCard({
    required this.monthly,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return WellnessCard(
      key: const Key('monthly_analysis_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _MiniMetricTile(
                label: '30d Consistency',
                value: '${monthly.activeDays}/30 days',
                isDark: isDark,
              ),
              const SizedBox(width: 8),
              _MiniMetricTile(
                label: 'Check-ins',
                value: '${monthly.checkInCount}',
                isDark: isDark,
              ),
              const SizedBox(width: 8),
              _MiniMetricTile(
                label: 'Activities',
                value: '${monthly.activitiesCount}',
                isDark: isDark,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            monthly.monthlySummary,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            monthly.progressSummary,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color:
                  isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          if (monthly.positivePeriodLabel != null ||
              monthly.difficultPeriodLabel != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (monthly.positivePeriodLabel != null)
                  Chip(
                    label: Text('Calmer Period: ${monthly.positivePeriodLabel}'),
                    backgroundColor: const Color(0xFF10B981).withOpacity(0.12),
                  ),
                if (monthly.difficultPeriodLabel != null)
                  Chip(
                    label:
                        Text('Challenging Period: ${monthly.difficultPeriodLabel}'),
                    backgroundColor: const Color(0xFFF97316).withOpacity(0.12),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PeriodActivityTimelineChartCard extends StatelessWidget {
  final String title;
  final List<PeriodTrendPoint> points;
  final bool isDark;

  const _PeriodActivityTimelineChartCard({
    required this.title,
    required this.points,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final hasAnyData =
        points.any((p) => p.checkInCount > 0 || p.activityCount > 0);
    final maxY = points
            .map((p) =>
                p.checkInCount > p.activityCount ? p.checkInCount : p.activityCount)
            .fold<int>(2, (prev, el) => el > prev ? el : prev)
            .toDouble() +
        1;

    return WellnessCard(
      key: const Key('checkin_activity_timeline_chart'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Row(
            children: [
              _LegendDot(color: AppColors.primary, label: 'Check-ins'),
              SizedBox(width: 14),
              _LegendDot(color: Color(0xFF10B981), label: 'Activities'),
            ],
          ),
          const SizedBox(height: 14),
          if (!hasAnyData)
            const SizedBox(
              height: 110,
              child: Center(
                child: Text(
                  'Log check-ins or complete wellness practices in this period to populate this timeline chart.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                ),
              ),
            )
          else
            SizedBox(
              height: 170,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: isDark
                          ? AppColors.darkDivider
                          : const Color(0xFFE5E7EB),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 26,
                        interval: 1,
                        getTitlesWidget: (val, _) => val % 1 == 0
                            ? Text(
                                '${val.toInt()}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textMuted,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= points.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              points[idx].label,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(points.length, (i) {
                    final pt = points[i];
                    return BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: pt.checkInCount.toDouble(),
                          color: AppColors.primary,
                          width: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        BarChartRodData(
                          toY: pt.activityCount.toDouble(),
                          color: const Color(0xFF10B981),
                          width: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PersonalizedInsightsCard extends StatelessWidget {
  final List<String> insights;
  final bool isDark;

  const _PersonalizedInsightsCard({
    required this.insights,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return WellnessCard(
      key: const Key('personalized_pattern_insights_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Personalized Pattern Insights',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color:
                      isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (insights.isEmpty)
            const Text(
              'You have not recorded enough check-ins yet to summarize personal patterns.',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            )
          else
            ...insights.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded,
                        size: 15, color: Color(0xFF10B981)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        line,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            'Observations highlight patterns across your self-reported entries and do not prove medical cause or diagnosis.',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textMuted,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;

  const _MiniMetricTile({
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color:
                    isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
