import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../domain/mood_analytics_summary.dart';

class MoodDistributionChartCard extends StatefulWidget {
  final MoodAnalyticsSummary summary;

  const MoodDistributionChartCard({
    super.key,
    required this.summary,
  });

  @override
  State<MoodDistributionChartCard> createState() =>
      _MoodDistributionChartCardState();
}

class _MoodDistributionChartCardState extends State<MoodDistributionChartCard> {
  int _touchedIndex = -1;

  String _formatPct(double pct) {
    if (pct == 0) return '0%';
    final rounded = pct.roundToDouble();
    if ((pct - rounded).abs() < 0.05) {
      return '${rounded.toInt()}%';
    }
    return '${pct.toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final total = widget.summary.filteredEntries.length;
    final activeSlices =
        widget.summary.distribution.where((d) => d.count > 0).toList();

    return WellnessCard(
      key: const Key('mood_distribution_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'Mood Distribution',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color:
                      isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              Text(
                '$total check-in${total == 1 ? '' : 's'}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 340;
              final chartWidget = SizedBox(
                width: isCompact ? double.infinity : 148,
                height: 156,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        pieTouchData: PieTouchData(
                          touchCallback: (event, response) {
                            setState(() {
                              if (!event.isInterestedForInteractions ||
                                  response == null ||
                                  response.touchedSection == null) {
                                _touchedIndex = -1;
                                return;
                              }
                              _touchedIndex = response
                                  .touchedSection!.touchedSectionIndex;
                            });
                          },
                        ),
                        sectionsSpace: 2.5,
                        centerSpaceRadius: 42,
                        startDegreeOffset: -90,
                        sections: activeSlices.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final stat = entry.value;
                          final isTouched = idx == _touchedIndex;
                          return PieChartSectionData(
                            color: stat.meta.color,
                            value: stat.count.toDouble(),
                            radius: isTouched ? 30 : 25,
                            showTitle: stat.percentage >= 14,
                            title: _formatPct(stat.percentage),
                            titleStyle: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$total',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const Text(
                          'Total',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );

              final legendWidget = Column(
                children: widget.summary.distribution.map((stat) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: stat.meta.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              stat.meta.emoji,
                              style: const TextStyle(fontSize: 13),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                stat.meta.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: stat.count > 0
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: stat.count > 0
                                      ? (isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.textPrimary)
                                      : AppColors.textMuted,
                                ),
                              ),
                            ),
                            Text(
                              '${stat.count} (${_formatPct(stat.percentage)})',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: stat.count > 0
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: stat.count > 0
                                    ? (isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary)
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (stat.percentage / 100.0).clamp(0.0, 1.0),
                            minHeight: 4.5,
                            backgroundColor: isDark
                                ? AppColors.darkDivider
                                : AppColors.divider.withOpacity(0.5),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              stat.meta.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );

              if (isCompact) {
                return Column(
                  children: [
                    chartWidget,
                    const SizedBox(height: 12),
                    legendWidget,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  chartWidget,
                  const SizedBox(width: 14),
                  Expanded(child: legendWidget),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
