import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class ActivityBreakdownChart extends StatelessWidget {
  final List<double> activityData;

  const ActivityBreakdownChart({super.key, required this.activityData});

  @override
  Widget build(BuildContext context) {
    if (activityData.isEmpty || activityData.every((v) => v <= 0)) {
      return const SizedBox(
        height: 140,
        child: Center(
          child: Text(
            'No activity or step logs yet for this timeframe.\nComplete a wellness practice or pair your wearable to populate bars.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.4),
          ),
        ),
      );
    }

    final maxVal = activityData.reduce(max);
    final safeMaxY = max(6000.0, ((maxVal * 1.2) / 1000).ceil() * 1000.0);
    final yInterval = max(1000.0, (safeMaxY / 3).roundToDouble());

    return LayoutBuilder(
      builder: (context, constraints) {
        final barW = constraints.maxWidth < 300 ? 10.0 : 14.0;
        return SizedBox(
          height: 165,
          child: BarChart(
            BarChartData(
              minY: 0,
              maxY: safeMaxY,
              gridData: const FlGridData(show: false),
              titlesData: FlTitlesData(
                show: true,
                topTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    interval: yInterval,
                    getTitlesWidget: (val, _) => Text(
                      val >= 1000
                          ? '${(val / 1000).toStringAsFixed(1)}k'
                          : '${val.toInt()}',
                      style: const TextStyle(
                          fontSize: 10, color: AppColors.textMuted),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                      if (idx >= 0 && idx < days.length) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            days[idx],
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              barGroups: activityData.take(7).toList().asMap().entries.map((e) {
                return BarChartGroupData(
                  x: e.key,
                  barRods: [
                    BarChartRodData(
                      toY: e.value,
                      color: AppColors.accentMintDark,
                      width: barW,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(6)),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }
}

