import 'dart:math';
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final points = summary.stressPoints;
    final dateFmt = DateFormat('MMM d');
    final tooltipFmt = DateFormat('MMM d, h:mm a');

    return WellnessCard(
      key: const Key('stress_trend_card'),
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
                'Stress Trend',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color:
                      isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const Text(
                'Scale: 1 – 10',
                style: TextStyle(
                  fontSize: 11.5,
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
            const SizedBox(height: 16),
            SizedBox(
              height: 185,
              child: LineChart(
                LineChartData(
                  clipData: const FlClipData.all(),
                  minX: 0,
                  maxX: max(1.0, (points.length - 1).toDouble()),
                  minY: 1,
                  maxY: 10,
                  lineTouchData: LineTouchData(
                    enabled: true,
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          final idx = spot.x.toInt();
                          if (idx < 0 || idx >= points.length) return null;
                          final p = points[idx];
                          return LineTooltipItem(
                            '${tooltipFmt.format(p.timestamp)}\nStress ${p.stressLevel}/10 • ${p.mood}',
                            const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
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
                    topTitles:
                        const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles:
                        const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        reservedSize: 28,
                        getTitlesWidget: (val, _) {
                          if (val != 1 && val != 4 && val != 7 && val != 10) {
                            return const SizedBox.shrink();
                          }
                          return Text(
                            val.toInt().toString(),
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textMuted,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        interval: max(1.0, (points.length / 4).ceilToDouble()),
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= points.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              dateFmt.format(points[idx].timestamp),
                              style: const TextStyle(
                                fontSize: 10,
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
                      curveSmoothness: 0.3,
                      color: const Color(0xFFF97316),
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) {
                          final level = spot.y.round();
                          return FlDotCirclePainter(
                            radius: 4.5,
                            color: Colors.white,
                            strokeWidth: 2.5,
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
          ],
        ],
      ),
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
