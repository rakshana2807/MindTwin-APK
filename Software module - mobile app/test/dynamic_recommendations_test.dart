import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mindtwin_ai/features/activities/domain/activity_models.dart';
import 'package:mindtwin_ai/features/digital_twin/domain/digital_twin_model.dart';
import 'package:mindtwin_ai/features/garden/domain/garden_models.dart';
import 'package:mindtwin_ai/features/insights/domain/wellness_recommendation_engine.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';
import 'package:mindtwin_ai/features/wearable/domain/sensor_data_model.dart';
import 'package:mindtwin_ai/repositories/insights_repository.dart';
import 'package:mindtwin_ai/services/export/report_export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Dynamic Personalised Wellness Recommendations', () {
    final now = DateTime(2026, 12, 10, 18, 0);

    test('1 & 6. Multiple mood check-ins with missing biometric data (no fabricated HR/SpO2)', () {
      final moods = [
        MoodEntry(
          id: 'm1',
          userId: 'u1',
          mood: 'Calm',
          intensity: 7,
          stressLevel: 3,
          timestamp: DateTime(2026, 12, 10, 9, 0),
        ),
        MoodEntry(
          id: 'm2',
          userId: 'u1',
          mood: 'Calm',
          intensity: 8,
          stressLevel: 2,
          timestamp: DateTime(2026, 12, 10, 13, 0),
        ),
        MoodEntry(
          id: 'm3',
          userId: 'u1',
          mood: 'Happy',
          intensity: 8,
          stressLevel: 2,
          timestamp: DateTime(2026, 12, 10, 17, 0),
        ),
      ];

      final recs = WellnessRecommendationEngine.generateStructured(
        reportType: 'Daily',
        periodMoods: moods,
        previousPeriodMoods: const [],
        periodActivities: const [],
        allActivities: const [],
        periodSensors: const [],
        gardenXP: 0,
        gardenPlantsCount: 0,
        referenceNow: now,
      );

      expect(recs.length, inInclusiveRange(3, 5));
      final moodRec = recs.firstWhere((r) => r.category == 'Mood Patterns');
      expect(moodRec.evidence, contains('Calm appeared in 2 of 3 check-ins'));
      // Never fabricates biometric numbers
      expect(recs.any((r) => r.category == 'Physiological Biometrics'), isFalse);
    });

    test('2. Only one check-in explains limited data honestly', () {
      final onlyOne = [
        MoodEntry(
          id: 'm1',
          userId: 'u1',
          mood: 'Neutral',
          intensity: 5,
          stressLevel: 5,
          timestamp: DateTime(2026, 12, 10, 11, 0),
        ),
      ];

      final recs = WellnessRecommendationEngine.generateStructured(
        reportType: 'Daily',
        periodMoods: onlyOne,
        previousPeriodMoods: const [],
        periodActivities: const [],
        allActivities: const [],
        periodSensors: const [],
        gardenXP: 0,
        gardenPlantsCount: 0,
        referenceNow: now,
      );

      final moodRec = recs.firstWhere((r) => r.category == 'Mood Patterns');
      expect(moodRec.observation.toLowerCase(), contains('only one check-in'));
      final stressRec = recs.firstWhere((r) => r.category == 'Stress Patterns');
      expect(stressRec.observation.toLowerCase(), contains('not enough stress ratings'));
    });

    test('3. Changing stress levels detect rising/elevated stress & suggest unexplored calming practice', () {
      final changingStress = [
        MoodEntry(
          id: 'm1',
          userId: 'u1',
          mood: 'Calm',
          intensity: 7,
          stressLevel: 3,
          timestamp: DateTime(2026, 12, 10, 8, 0),
        ),
        MoodEntry(
          id: 'm2',
          userId: 'u1',
          mood: 'Neutral',
          intensity: 6,
          stressLevel: 4,
          timestamp: DateTime(2026, 12, 10, 11, 0),
        ),
        MoodEntry(
          id: 'm3',
          userId: 'u1',
          mood: 'Stressed',
          intensity: 4,
          stressLevel: 8,
          timestamp: DateTime(2026, 12, 10, 15, 0),
        ),
        MoodEntry(
          id: 'm4',
          userId: 'u1',
          mood: 'Anxious',
          intensity: 3,
          stressLevel: 9,
          timestamp: DateTime(2026, 12, 10, 17, 30),
        ),
      ];

      final recs = WellnessRecommendationEngine.generateStructured(
        reportType: 'Daily',
        periodMoods: changingStress,
        previousPeriodMoods: const [],
        periodActivities: const [],
        allActivities: const [],
        periodSensors: const [],
        gardenXP: 0,
        gardenPlantsCount: 0,
        referenceNow: now,
      );

      final stressRec = recs.firstWhere((r) => r.category == 'Stress Patterns');
      expect(stressRec.evidence, contains('range 3-9/10'));
      expect(stressRec.evidence, contains('2 elevated (>=7)'));
      expect(stressRec.evidence, contains('rising'));
    });

    test('4 & 5. Zero activities vs completed activities + Sanctuary XP produce distinct recommendations', () {
      final moods = [
        MoodEntry(
          id: 'm1',
          userId: 'u1',
          mood: 'Happy',
          intensity: 8,
          stressLevel: 2,
          timestamp: DateTime(2026, 12, 10, 9, 0),
        ),
        MoodEntry(
          id: 'm2',
          userId: 'u1',
          mood: 'Happy',
          intensity: 8,
          stressLevel: 3,
          timestamp: DateTime(2026, 12, 10, 15, 0),
        ),
      ];

      final noActRecs = WellnessRecommendationEngine.generateStructured(
        reportType: 'Daily',
        periodMoods: moods,
        previousPeriodMoods: const [],
        periodActivities: const [],
        allActivities: const [],
        periodSensors: const [],
        gardenXP: 0,
        gardenPlantsCount: 0,
        referenceNow: now,
      );

      final withActRecs = WellnessRecommendationEngine.generateStructured(
        reportType: 'Daily',
        periodMoods: moods,
        previousPeriodMoods: const [],
        periodActivities: [
          ActivityCompletionRecord(
            id: 'a1',
            activityId: 'calm-flow',
            activityTitle: 'Calm Flow',
            durationSeconds: 180,
            completedAt: DateTime(2026, 12, 10, 12, 0),
          ),
        ],
        allActivities: [
          ActivityCompletionRecord(
            id: 'a1',
            activityId: 'calm-flow',
            activityTitle: 'Calm Flow',
            durationSeconds: 180,
            completedAt: DateTime(2026, 12, 10, 12, 0),
          ),
        ],
        periodSensors: [
          SensorData(
            heartRate: 72,
            spo2: 98,
            eda: 1.2,
            steps: 2500,
            timestamp: DateTime(2026, 12, 10, 14, 0),
          ),
        ],
        gardenXP: 580,
        gardenPlantsCount: 7,
        garden: DigitalGardenState.defaultState(ownerUid: 'u1')
            .copyWith(lifetimeGardenXP: 580),
        referenceNow: now,
      );

      final noActItem =
          noActRecs.firstWhere((r) => r.category == 'Wellness Activities');
      final withActItem =
          withActRecs.firstWhere((r) => r.category == 'Wellness Activities');
      expect(noActItem.observation, contains('No wellness practices'));
      expect(withActItem.evidence, contains('Calm Flow (1x)'));
      expect(withActItem.nextStep, isNot(contains('Calm Flow'))); // suggests unexplored

      final gardenItem =
          withActRecs.firstWhere((r) => r.category == 'Digital Garden');
      expect(gardenItem.evidence, contains('580 Sanctuary XP'));

      final bioItem = withActRecs
          .firstWhere((r) => r.category == 'Physiological Biometrics');
      expect(bioItem.evidence, contains('72.0 bpm'));
      expect(bioItem.evidence, contains('98.0%'));
    });

    test('7. Several days of historical records compare prior period and sync identically to PDF', () async {
      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));
      final repo = InsightsRepository();
      final twin = DigitalTwinModel.demoModel('hist_user').copyWith(
        wellbeingScore: 76,
        checkinStreak: 4,
      );
      final garden = DigitalGardenState.defaultState(ownerUid: 'hist_user')
          .copyWith(lifetimeGardenXP: 410);

      final report = await repo.getReportForUser(
        'hist_user',
        'Daily',
        preloadedMoods: [
          MoodEntry(
            id: 't1',
            userId: 'hist_user',
            mood: 'Calm',
            intensity: 8,
            stressLevel: 3,
            timestamp: today,
          ),
          MoodEntry(
            id: 't2',
            userId: 'hist_user',
            mood: 'Calm',
            intensity: 7,
            stressLevel: 4,
            timestamp: today.subtract(const Duration(hours: 2)),
          ),
          MoodEntry(
            id: 'y1',
            userId: 'hist_user',
            mood: 'Stressed',
            intensity: 4,
            stressLevel: 8,
            timestamp: yesterday,
          ),
          MoodEntry(
            id: 'y2',
            userId: 'hist_user',
            mood: 'Stressed',
            intensity: 5,
            stressLevel: 7,
            timestamp: yesterday.subtract(const Duration(hours: 3)),
          ),
        ],
        preloadedActivities: const [],
        preloadedGarden: garden,
        preloadedTwin: twin,
      );

      expect(report.gardenXP, 410);
      expect(report.recommendations.any((r) => r.contains('shifted from prior dominant mood (Stressed)')), isTrue);

      final pdfText = ascii.decode(
        ReportExportService.buildPdfBytes(
          report,
          twin: twin,
          garden: garden,
          userName: 'Rakshana',
        ),
      );
      expect(pdfText, contains('410 XP'));
      expect(pdfText, contains('shifted from prior dominant mood'));
    });
  });
}
