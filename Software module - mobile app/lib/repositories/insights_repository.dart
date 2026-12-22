import 'dart:math';
import '../features/activities/domain/activity_models.dart';
import '../features/digital_twin/domain/digital_twin_model.dart';
import '../features/garden/domain/garden_models.dart';
import '../features/insights/domain/wellness_recommendation_engine.dart';
import '../features/insights/domain/wellness_report_model.dart';
import '../features/mood_tracking/domain/mood_entry_model.dart';
import '../features/video_checkins/domain/video_checkin_model.dart';
import '../features/wearable/domain/sensor_data_model.dart';
import '../services/firebase/firestore_service.dart';

class InsightsRepository {
  Future<WellnessReportModel> getReport(String type) async {
    return getReportForUser('demo_user_001', type);
  }

  Future<WellnessReportModel> getReportForUser(
    String userId,
    String type, {
    List<MoodEntry>? preloadedMoods,
    List<VideoCheckinRecord>? preloadedVideos,
    List<ActivityCompletionRecord>? preloadedActivities,
    List<SensorData>? preloadedSensors,
    DigitalGardenState? preloadedGarden,
    DigitalTwinModel? preloadedTwin,
  }) async {
    final now = DateTime.now();
    final cutoff = type == 'Daily'
        ? DateTime(now.year, now.month, now.day)
        : type == 'Weekly'
            ? now.subtract(const Duration(days: 7))
            : now.subtract(const Duration(days: 30));
    final previousCutoff = type == 'Daily'
        ? cutoff.subtract(const Duration(days: 1))
        : type == 'Weekly'
            ? cutoff.subtract(const Duration(days: 7))
            : cutoff.subtract(const Duration(days: 30));

    final allMoods =
        preloadedMoods ?? await FirestoreService.getMoodEntries(userId);
    final allVideos = preloadedVideos ??
        (await FirestoreService.getVideoCheckins(userId))
            .map(VideoCheckinRecord.fromMap)
            .toList();
    final allSensors = preloadedSensors ??
        await FirestoreService.getRecentSensorReadings(userId);
    final allActivitiesRaw = preloadedActivities == null
        ? await FirestoreService.getActivityCompletions(userId)
        : const <Map<String, dynamic>>[];
    final allActivityModels = preloadedActivities ??
        allActivitiesRaw.map(ActivityCompletionRecord.fromMap).toList();
    final gardenRaw = preloadedGarden == null
        ? await FirestoreService.getGardenState(userId)
        : null;

    final permittedVideoAsMoods = allVideos
        .where((v) =>
            v.allowInsightAndMindyUse &&
            v.mood != null &&
            v.mood!.trim().isNotEmpty)
        .map(
          (v) => MoodEntry(
            id: v.id,
            userId: v.userId,
            mood: v.mood!,
            intensity: v.stressLevel != null
                ? (11 - v.stressLevel!).clamp(1, 10)
                : 6,
            stressLevel: v.stressLevel,
            notes: v.writtenReflection,
            emotionTags: v.tags,
            timestamp: v.timestamp,
          ),
        )
        .toList();
    final combinedMoods = [...allMoods, ...permittedVideoAsMoods]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final periodMoods =
        combinedMoods.where((m) => !m.timestamp.isBefore(cutoff)).toList();
    final previousPeriodMoods = combinedMoods
        .where((m) =>
            !m.timestamp.isBefore(previousCutoff) &&
            m.timestamp.isBefore(cutoff))
        .toList();
    final periodSensors =
        allSensors.where((s) => !s.timestamp.isBefore(cutoff)).toList();
    final periodActivities = allActivityModels
        .where((a) => !a.completedAt.isBefore(cutoff))
        .toList();

    final gardenXP = preloadedGarden?.lifetimeGardenXP ??
        (gardenRaw?['lifetimeGardenXP'] as num?)?.toInt() ??
        0;
    final gardenPlantsCount = preloadedGarden?.plants.length ??
        (gardenRaw?['plants'] as List<dynamic>?)?.length ??
        0;

    final dynamicRecommendations = WellnessRecommendationEngine.generateFormatted(
      reportType: type,
      periodMoods: periodMoods,
      previousPeriodMoods: previousPeriodMoods,
      periodActivities: periodActivities,
      allActivities: allActivityModels,
      periodSensors: periodSensors,
      gardenXP: gardenXP,
      gardenPlantsCount: gardenPlantsCount,
      garden: preloadedGarden,
      twin: preloadedTwin,
      referenceNow: now,
    );

    if (periodMoods.isEmpty &&
        periodSensors.isEmpty &&
        periodActivities.isEmpty) {
      final emptyReport = WellnessReportModel(
        id: 'rep_${type.toLowerCase()}_$userId',
        type: type,
        dateRange: type == 'Daily'
            ? 'Today'
            : (type == 'Weekly' ? 'Past 7 Days' : 'Past 30 Days'),
        averageHeartRate: 0,
        averageSpo2: 0,
        averageEda: 0,
        dominantMood: 'No entries yet',
        averageMoodIntensity: 0,
        totalSteps: 0,
        moodCheckInsCount: 0,
        activitiesCompletedCount: 0,
        gardenXP: gardenXP,
        gardenPlantsCount: gardenPlantsCount,
        hasLiveSensors: false,
        recommendations: dynamicRecommendations,
        hrTrendData: const [],
        moodTrendData: const [],
        activityTrendData: const [],
      );
      await FirestoreService.saveWellnessReport(
        userId,
        type,
        emptyReport.toMap(),
      );
      return emptyReport;
    }

    final moodFreq = <String, int>{};
    for (final m in periodMoods) {
      moodFreq[m.mood] = (moodFreq[m.mood] ?? 0) + 1;
    }
    String dominantMood =
        periodMoods.isNotEmpty ? periodMoods.first.mood : 'No mood check-ins';
    int maxFreq = 0;
    for (final e in moodFreq.entries) {
      if (e.value > maxFreq) {
        maxFreq = e.value;
        dominantMood = e.key;
      }
    }

    final avgIntensity = periodMoods.isNotEmpty
        ? (periodMoods.map((m) => m.intensity).reduce((a, b) => a + b) /
                periodMoods.length)
            .round()
        : 0;

    final hrs = periodSensors
        .where((s) => s.heartRate != null)
        .map((s) => s.heartRate!)
        .toList();
    final spo2s = periodSensors
        .where((s) => s.spo2 != null)
        .map((s) => s.spo2!)
        .toList();
    final edas = periodSensors
        .where((s) => s.eda != null)
        .map((s) => s.eda!)
        .toList();
    final steps = periodSensors
        .where((s) => s.steps != null)
        .map((s) => s.steps!)
        .toList();

    final avgHr = hrs.isNotEmpty ? hrs.reduce((a, b) => a + b) / hrs.length : 0.0;
    final avgSpo2 =
        spo2s.isNotEmpty ? spo2s.reduce((a, b) => a + b) / spo2s.length : 0.0;
    final avgEda =
        edas.isNotEmpty ? edas.reduce((a, b) => a + b) / edas.length : 0.0;
    final totalSteps = steps.isNotEmpty ? steps.reduce(max) : 0;

    final hrTrend =
        hrs.isNotEmpty ? hrs.take(10).toList().reversed.toList() : const <double>[];
    final moodTrend = periodMoods.isNotEmpty
        ? periodMoods
            .take(10)
            .map((m) => m.intensity.toDouble())
            .toList()
            .reversed
            .toList()
        : const <double>[];

    final actCountsByDay = List<double>.filled(7, 0);
    for (final a in periodActivities) {
      final idx = (a.completedAt.weekday - 1).clamp(0, 6);
      actCountsByDay[idx] += 1000;
    }

    final report = WellnessReportModel(
      id: 'rep_${type.toLowerCase()}_$userId',
      type: type,
      dateRange: type == 'Daily'
          ? 'Today (${periodMoods.length} check-ins)'
          : (type == 'Weekly' ? 'Past 7 Days' : 'Past 30 Days'),
      averageHeartRate: double.parse(avgHr.toStringAsFixed(1)),
      averageSpo2: double.parse(avgSpo2.toStringAsFixed(1)),
      averageEda: double.parse(avgEda.toStringAsFixed(2)),
      dominantMood: dominantMood,
      averageMoodIntensity: avgIntensity,
      totalSteps: totalSteps,
      moodCheckInsCount: periodMoods.length,
      activitiesCompletedCount: periodActivities.length,
      gardenXP: gardenXP,
      gardenPlantsCount: gardenPlantsCount,
      hasLiveSensors: hrs.isNotEmpty,
      recommendations: dynamicRecommendations,
      hrTrendData: hrTrend,
      moodTrendData: moodTrend,
      activityTrendData: actCountsByDay.any((v) => v > 0)
          ? actCountsByDay
          : const <double>[],
    );

    await FirestoreService.saveWellnessReport(userId, type, report.toMap());
    return report;
  }
}
