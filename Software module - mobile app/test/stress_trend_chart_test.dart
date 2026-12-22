import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/features/insights/domain/mood_analytics_summary.dart';
import 'package:mindtwin_ai/features/insights/presentation/widgets/stress_trend_chart.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';

void main() {
  group('StressTrendChartCard date labels and layout', () {
    test('buildAxisDateLabels never repeats the same calendar date', () {
      final points = [
        StressDataPoint(
          timestamp: DateTime(2026, 12, 8, 9, 0),
          stressLevel: 4,
          mood: 'Calm',
        ),
        StressDataPoint(
          timestamp: DateTime(2026, 12, 8, 20, 0),
          stressLevel: 6,
          mood: 'Neutral',
        ),
        StressDataPoint(
          timestamp: DateTime(2026, 12, 9, 10, 0),
          stressLevel: 7,
          mood: 'Stressed',
        ),
        StressDataPoint(
          timestamp: DateTime(2026, 12, 10, 8, 30),
          stressLevel: 8,
          mood: 'Anxious',
        ),
        StressDataPoint(
          timestamp: DateTime(2026, 12, 10, 14, 0),
          stressLevel: 5,
          mood: 'Calm',
        ),
        StressDataPoint(
          timestamp: DateTime(2026, 12, 10, 21, 0),
          stressLevel: 3,
          mood: 'Happy',
        ),
      ];

      final labels = StressTrendChartCard.buildAxisDateLabels(points, maxLabels: 4);
      final orderedKeys = labels.keys.toList()..sort();
      final orderedValues = [for (final k in orderedKeys) labels[k]!];

      expect(orderedValues, ['Dec 8', 'Dec 9', 'Dec 10']);
      expect(orderedValues.toSet().length, orderedValues.length);
    });

    test('buildAxisDateLabels spaces >maxLabels days cleanly without duplicates', () {
      final points = [
        for (int d = 1; d <= 10; d++)
          StressDataPoint(
            timestamp: DateTime(2026, 12, d, 12, 0),
            stressLevel: (d % 8) + 2,
            mood: 'Neutral',
          ),
      ];

      final labels = StressTrendChartCard.buildAxisDateLabels(points, maxLabels: 4);
      final orderedKeys = labels.keys.toList()..sort();
      final orderedValues = [for (final k in orderedKeys) labels[k]!];

      expect(orderedValues.length, 4);
      expect(orderedValues.first, 'Dec 1');
      expect(orderedValues.last, 'Dec 10');
      expect(orderedValues.toSet().length, 4);
    });

    testWidgets('renders Stress Trend cleanly on 360px mobile without duplicate dates or overflow',
        (tester) async {
      final entries = [
        MoodEntry(
          id: 'm1',
          userId: 'u1',
          mood: 'Calm',
          intensity: 4,
          stressLevel: 3,
          timestamp: DateTime(2026, 12, 8, 9, 0),
        ),
        MoodEntry(
          id: 'm2',
          userId: 'u1',
          mood: 'Stressed',
          intensity: 7,
          stressLevel: 7,
          timestamp: DateTime(2026, 12, 9, 11, 0),
        ),
        MoodEntry(
          id: 'm3',
          userId: 'u1',
          mood: 'Anxious',
          intensity: 8,
          stressLevel: 8,
          timestamp: DateTime(2026, 12, 10, 9, 0),
        ),
        MoodEntry(
          id: 'm4',
          userId: 'u1',
          mood: 'Calm',
          intensity: 5,
          stressLevel: 4,
          timestamp: DateTime(2026, 12, 10, 18, 0),
        ),
      ];

      final summary = MoodAnalyticsSummary(
        range: MoodAnalyticsRange.last7Days,
        totalMoodEntriesCount: entries.length,
        filteredEntries: entries,
        distribution: const [],
        timelineDays: const [],
        stressPoints: [
          for (final e in entries)
            StressDataPoint(
              timestamp: e.timestamp,
              stressLevel: e.stressLevel!,
              mood: e.mood,
            ),
        ],
        averageStress: 5.5,
        highestStress: 8,
        lowestStress: 3,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: StressTrendChartCard(summary: summary),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stress Trend'), findsOneWidget);
      expect(find.text('Avg Stress'), findsOneWidget);
      expect(find.text('Highest'), findsOneWidget);
      expect(find.text('Lowest'), findsOneWidget);
      expect(find.text('Low (1–3)'), findsOneWidget);
      expect(find.text('Moderate (4–6)'), findsOneWidget);
      expect(find.text('High (7–10)'), findsOneWidget);
      expect(find.text('Dec 8'), findsOneWidget);
      expect(find.text('Dec 9'), findsOneWidget);
      expect(find.text('Dec 10'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
