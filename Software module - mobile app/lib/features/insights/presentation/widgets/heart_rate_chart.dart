import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class HeartRateChart extends StatelessWidget {
  final List<double> hrData;

  const HeartRateChart({super.key, required this.hrData});

  @override
  Widget build(BuildContext context) {
    if (hrData.isEmpty) {
      return const SizedBox(
        height: 140,
        child: Center(
          child: Text(
            'No wearable heart rate data recorded yet.\nConnect your ESP32 band under Vitals to plot trends.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.4),
          ),
        ),
      );
    }

    final spots = <FlSpot>[];
    for (int i = 0; i < hrData.length; i++) {
      spots.add(FlSpot(i.toDouble(), hrData[i]));
    }

    final minHr = hrData.reduce(min);
    final maxHr = hrData.reduce(max);
    final chartMinY = max(40.0, ((minHr - 8) ~/ 5) * 5.0);
    final chartMaxY = min(180.0, ((maxHr + 10) ~/ 5) * 5.0);
    final safeMaxX = hrData.length > 1 ? (hrData.length - 1).toDouble() : 1.0;

    final bottomStep = hrData.length > 6 ? 2.0 : 1.0;

    return SizedBox(
      height: 185,
      child: LineChart(
        LineChartData(
          clipData: const FlClipData.all(),
          minX: 0,
          maxX: safeMaxX,
          minY: chartMinY,
          maxY: max(chartMinY + 20, chartMaxY),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 10,
            getDrawingHorizontalLine: (val) => FlLine(
              color: AppColors.divider.withOpacity(0.4),
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 10,
                reservedSize: 34,
                getTitlesWidget: (val, _) => Text(
                  val.toInt().toString(),
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: bottomStep,
                getTitlesWidget: (val, _) {
                  final idx = val.toInt();
                  if (idx < 0 || idx >= hrData.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'P${idx + 1}',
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
              spots: spots,
              isCurved: hrData.length > 2,
              curveSmoothness: 0.35,
              color: const Color(0xFFEF4444),
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                  radius: 4,
                  color: Colors.white,
                  strokeWidth: 2.5,
                  strokeColor: const Color(0xFFEF4444),
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFEF4444).withOpacity(0.2),
                    const Color(0xFFEF4444).withOpacity(0.0),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

