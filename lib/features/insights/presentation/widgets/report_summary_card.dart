import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../domain/wellness_report_model.dart';

class ReportSummaryCard extends StatelessWidget {
  final WellnessReportModel report;

  const ReportSummaryCard({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return WellnessCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 300;
          final items = [
            _SummaryTileData(
              label: 'Avg Heart Rate',
              value: report.averageHeartRate > 0
                  ? '${report.averageHeartRate.toStringAsFixed(1)} bpm'
                  : '--',
              icon: Icons.favorite_rounded,
              color: const Color(0xFFEF4444),
            ),
            _SummaryTileData(
              label: 'Avg SpO2',
              value: report.averageSpo2 > 0
                  ? '${report.averageSpo2.toStringAsFixed(1)}%'
                  : '--',
              icon: Icons.air_rounded,
              color: const Color(0xFF3B82F6),
            ),
            _SummaryTileData(
              label: 'Dominant Mood',
              value: report.dominantMood,
              icon: Icons.mood_rounded,
              color: AppColors.primary,
            ),
            _SummaryTileData(
              label: 'Tracked Steps',
              value: report.totalSteps > 0 ? '${report.totalSteps} steps' : '--',
              icon: Icons.directions_walk_rounded,
              color: const Color(0xFF10B981),
            ),
            _SummaryTileData(
              label: 'Practices Done',
              value:
                  '${report.activitiesCompletedCount} (${report.moodCheckInsCount} moods)',
              icon: Icons.spa_rounded,
              color: AppColors.primary,
            ),
            _SummaryTileData(
              label: 'Sanctuary XP',
              value:
                  '${report.gardenXP} XP (${report.gardenPlantsCount} plants)',
              icon: Icons.yard_rounded,
              color: const Color(0xFF059669),
            ),
          ];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Responsive Header (prevents 5px/23px RenderFlex overflow on narrow screens)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    '${report.type} Wellness Summary',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryLight.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      report.dateRange,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (isNarrow)
                for (int i = 0; i < items.length; i++) ...[
                  _buildItem(items[i], isDark),
                  if (i < items.length - 1) const SizedBox(height: 10),
                ]
              else
                for (int i = 0; i < items.length; i += 2) ...[
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _buildItem(items[i], isDark)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildItem(items[i + 1], isDark)),
                      ],
                    ),
                  ),
                  if (i + 2 < items.length) const SizedBox(height: 10),
                ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildItem(_SummaryTileData data, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(data.icon, size: 15, color: data.color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            data.value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryTileData {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryTileData({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
}
