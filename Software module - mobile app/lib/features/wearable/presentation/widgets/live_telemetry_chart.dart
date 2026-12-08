import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class LiveTelemetryChart extends StatelessWidget {
  final double currentHr;

  const LiveTelemetryChart({super.key, required this.currentHr});

  @override
  Widget build(BuildContext context) {
    // Generate simulated dynamic PPG wave pulse relative to currentHr
    final spots = [
      FlSpot(0, currentHr - 2),
      FlSpot(1, currentHr + 1),
      FlSpot(2, currentHr - 1),
      FlSpot(2.8, currentHr - 3),
      FlSpot(3.2, currentHr + 14), // Systolic peak
      FlSpot(3.6, currentHr - 6),
      FlSpot(4.2, currentHr + 2), // Dicrotic notch
      FlSpot(5, currentHr),
      FlSpot(6, currentHr - 1),
      FlSpot(7, currentHr + 2),
    ];

    return SizedBox(
      height: 120,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: 7,
          minY: currentHr - 10,
          maxY: currentHr + 20,
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.25,
              color: const Color(0xFFEF4444),
              barWidth: 2.5,
              dotData: const FlDotData(show: false),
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
