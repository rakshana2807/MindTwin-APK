import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../domain/mood_analytics_summary.dart';

class StressTrendChartCard extends StatelessWidget {
  final MoodAnalyticsSummary summary;

  const StressTrendChartCard({
    super.key,
    required this.summary,
  });

  Color _colorForStress(int level) {
    if (level >= 7) return const Color(0xFFEF4444);
    if (level >= 4) return const Color(0xFFF59E0B);
    return const Color(0xFF10B981);
  }

  String _severityLabel(int level) {
    if (level >= 7) return 'High';
    if (level >= 4) return 'Moderate';
    return 'Low';
  }

  /// Selects at most one X-axis date label per unique calendar day, spaced
  /// evenly up to [maxLabels] so repeated same-day check-ins never overlap.
  static Map<int, String> buildAxisDateLabels(
    List<StressDataPoint> points, {
    int maxLabels = 4,
  }) {
    if (points.isEmpty || maxLabels <= 0) return const {};

    final dateFmt = DateFormat('MMM d');
    final dayBuckets = <DateTime, List<int>>{};
    final orderedDays = <DateTime>[];

    for (int i = 0; i < points.length; i++) {
      final ts = points[i].timestamp;
      final day = DateTime(ts.year, ts.month, ts.day);
      final bucket = dayBuckets[day];
      if (bucket == null) {
        dayBuckets[day] = [i];
        orderedDays.add(day);
      } else {
        bucket.add(i);
      }
    }

    final selectedDays = <DateTime>[];
    if (orderedDays.length <= maxLabels) {
      selectedDays.addAll(orderedDays);
    } else if (maxLabels == 1) {
      selectedDays.add(orderedDays.last);
    } else {
      final step = (orderedDays.length - 1) / (maxLabels - 1);
      final usedIndices = <int>{};
      for (int slot = 0; slot < maxLabels; slot++) {
        final dayIdx = (slot * step).round().clamp(0, orderedDays.length - 1);
        if (usedIndices.add(dayIdx)) {
          selectedDays.add(orderedDays[dayIdx]);
        }
      }
    }

    final labels = <int, String>{};
    for (final day in selectedDays) {
      final indices = dayBuckets[day]!;
      final representativeIdx = indices[indices.length ~/ 2];
      labels[representativeIdx] = dateFmt.format(day);
    }
    return labels;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final points = summary.stressPoints;
    final tooltipFmt = DateFormat('MMM d, h:mm a');
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 360;
    final maxDateLabels = screenWidth < 360 ? 3 : (screenWidth < 520 ? 4 : 5);
    final axisLabels = buildAxisDateLabels(points, maxLabels: maxDateLabels);
    final chartHeight = isCompact ? 210.0 : 225.0;

    return WellnessCard(
      key: const Key('stress_trend_card'),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 14 : 18,
        vertical: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Stress Trend',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              const Text(
                'Scale: 1 – 10',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (points.isEmpty)
            const SizedBox(
              height: 110,
              child: Center(
                child: Text(
                  'No stress ratings logged for this timeframe yet.\nAdjust the stress slider during a mood check-in to plot trends.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                    height: 1.4,
                  ),
                ),
              ),
            )
          else ...[
            // Summary metrics row: Average, Highest, Lowest
            Row(
              children: [
                Expanded(
                  child: _StressStatPill(
                    label: 'Avg Stress',
                    value: '${summary.averageStress!.toStringAsFixed(1)}/10',
                    color: AppColors.primary,
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StressStatPill(
                    label: 'Highest',
                    value: '${summary.highestStress}/10',
                    color: const Color(0xFFEF4444),
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StressStatPill(
                    label: 'Lowest',
                    value: '${summary.lowestStress}/10',
                    color: const Color(0xFF10B981),
                    isDark: isDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _SeverityLegendItem(
                  label: 'Low (1–3)',
                  color: Color(0xFF10B981),
                ),
                _SeverityLegendItem(
                  label: 'Moderate (4–6)',
                  color: Color(0xFFF59E0B),
                ),
                _SeverityLegendItem(
                  label: 'High (7–10)',
                  color: Color(0xFFEF4444),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: chartHeight,
              child: Padding(
                padding: const EdgeInsets.only(right: 10, top: 6, bottom: 2),
                child: LineChart(
                  LineChartData(
                    clipData: const FlClipData.none(),
                    minX: points.length == 1 ? -0.5 : -0.35,
                    maxX: points.length == 1
                        ? 0.5
                        : (points.length - 1).toDouble() + 0.35,
                    minY: 0.5,
                    maxY: 10.5,
                    lineTouchData: LineTouchData(
                      enabled: true,
                      handleBuiltInTouches: true,
                      touchSpotThreshold: 22,
                      touchTooltipData: LineTouchTooltipData(
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        tooltipPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        getTooltipColor: (_) =>
                            const Color(0xFF0F172A).withOpacity(0.92),
                        getTooltipItems: (touchedSpots) {
                          return touchedSpots.map((spot) {
                            final idx = spot.x.round();
                            if (idx < 0 || idx >= points.length) return null;
                            final p = points[idx];
                            return LineTooltipItem(
                              '${tooltipFmt.format(p.timestamp)}\n'
                              'Stress ${p.stressLevel}/10 (${_severityLabel(p.stressLevel)}) • ${p.mood}',
                              const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          }).toList();
                        },
                      ),
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: 1,
                      checkToShowHorizontalLine: (v) =>
                          v == 1 || v == 4 || v == 7 || v == 10,
                      getDrawingHorizontalLine: (val) => FlLine(
                        color: AppColors.divider.withOpacity(0.45),
                        strokeWidth: 1,
                      ),
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 1,
                          reservedSize: 32,
                          getTitlesWidget: (val, meta) {
                            if (val != 1 && val != 4 && val != 7 && val != 10) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              axisSide: meta.axisSide,
                              space: 8,
                              child: Text(
                                val.toInt().toString(),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 32,
                          interval: 1,
                          getTitlesWidget: (val, meta) {
                            if ((val - val.roundToDouble()).abs() > 0.001) {
                              return const SizedBox.shrink();
                            }
                            final idx = val.round();
                            final label = axisLabels[idx];
                            if (label == null) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              axisSide: meta.axisSide,
                              space: 10,
                              fitInside: SideTitleFitInsideData.fromTitleMeta(
                                meta,
                                distanceFromEdge: 4,
                              ),
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.visible,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (int i = 0; i < points.length; i++)
                            FlSpot(
                              i.toDouble(),
                              points[i].stressLevel.toDouble(),
                            ),
                        ],
                        isCurved: points.length > 2,
                        curveSmoothness: 0.28,
                        color: const Color(0xFFF97316),
                        barWidth: 3,
                        isStrokeCapRound: true,
                        dotData: FlDotData(
                          show: true,
                          getDotPainter: (spot, percent, barData, index) {
                            final level = spot.y.round();
                            return FlDotCirclePainter(
                              radius: points.length > 14 ? 3.5 : 4.5,
                              color: Colors.white,
                              strokeWidth: 2.3,
                              strokeColor: _colorForStress(level),
                            );
                          },
                        ),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFFF97316).withOpacity(0.24),
                              const Color(0xFFF97316).withOpacity(0.0),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SeverityLegendItem extends StatelessWidget {
  final String label;
  final Color color;

  const _SeverityLegendItem({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _StressStatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool isDark;

  const _StressStatPill({
    required this.label,
    required this.value,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withOpacity(0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
