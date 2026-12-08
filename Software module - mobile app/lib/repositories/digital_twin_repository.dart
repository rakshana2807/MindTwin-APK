import 'dart:math';
import '../features/digital_twin/domain/digital_twin_model.dart';
import '../features/mood_tracking/domain/mood_entry_model.dart';
import '../features/wearable/domain/sensor_data_model.dart';
import '../services/api/fastapi_digital_twin_service.dart';
import '../services/firebase/firestore_service.dart';

class DigitalTwinRepository {
  final FastApiDigitalTwinService _fastApiService;

  DigitalTwinRepository({FastApiDigitalTwinService? fastApiService})
      : _fastApiService = fastApiService ?? FastApiDigitalTwinService();

  Future<DigitalTwinModel> getTwinProfile(String userId) async {
    final healthFuture = _fastApiService.checkBackendHealth();
    final storedFuture = FirestoreService.getDigitalTwinState(userId);
    final moodsFuture = FirestoreService.getMoodEntries(userId);
    final activitiesFuture = FirestoreService.getActivityCompletions(userId);
    final gardenFuture = FirestoreService.getGardenState(userId);

    final health = await healthFuture;
    final stored = await storedFuture;
    final moods = await moodsFuture;
    final activities = await activitiesFuture;
    final gardenRaw = await gardenFuture;

    final isConnected = health != null;
    final aiModel = health?['ai_model']?.toString() ?? 'FastAPI Active';

    // Keep demo baseline metrics cleanly intact for explicit demo user only when no user moods yet
    if (userId == 'demo_user_001' && stored == null && moods.isEmpty) {
      return DigitalTwinModel.demoModel(userId).copyWith(
        isBackendConnected: isConnected,
        isDemo: true,
        syncStatus: isConnected ? 'FastAPI Healthy ($aiModel)' : 'Demo Baseline',
      );
    }

    final gardenXP = (gardenRaw?['lifetimeGardenXP'] as num?)?.toInt() ?? 0;
    final gardenPlantsCount =
        (gardenRaw?['plants'] as List<dynamic>?)?.length ?? 0;
    final uniqueActivityCount = activities
        .map((a) => a['activityId']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .length;

    // Derive twin metrics from real Firestore/cached mood entries, stress ratings, activities & garden XP
    final derived = _computeFromUserData(
      userId: userId,
      moods: moods,
      activityCount: activities.length,
      uniqueActivityCount: uniqueActivityCount,
      gardenXP: gardenXP,
      gardenPlantsCount: gardenPlantsCount,
      stored: stored,
      isBackendConnected: isConnected,
      aiModel: aiModel,
      isDemoUser: userId == 'demo_user_001',
    );

    await FirestoreService.saveDigitalTwinState(userId, derived.toMap());
    return derived;
  }

  Future<void> saveTwinState(String userId, DigitalTwinModel model) async {
    await FirestoreService.saveDigitalTwinState(userId, model.toMap());
  }

  DigitalTwinModel _computeFromUserData({
    required String userId,
    required List<MoodEntry> moods,
    required int activityCount,
    int uniqueActivityCount = 0,
    required int gardenXP,
    int gardenPlantsCount = 0,
    Map<String, dynamic>? stored,
    required bool isBackendConnected,
    required String aiModel,
    bool isDemoUser = false,
  }) {
    if (moods.isEmpty) {
      return DigitalTwinModel(
        userId: userId,
        syncStatus: isBackendConnected ? 'FastAPI Healthy ($aiModel)' : 'Cloud Synced',
        lastSyncTime: DateTime.now(),
        baselineStatus: activityCount > 0
            ? 'Calibrated with $activityCount mindful activit${activityCount == 1 ? 'y' : 'ies'}'
            : 'Log your first mood check-in to calibrate your Twin',
        resilienceIndex: min(0.85, 0.55 + activityCount * 0.03),
        recoveryBalance: min(0.90, 0.55 + (activityCount * 0.04) + (gardenXP * 0.001)),
        autonomicStability: 0.65,
        circadianPhase: DateTime.now().hour < 12
            ? 'Morning Rhythm'
            : (DateTime.now().hour < 18 ? 'Active Daylight' : 'Evening Wind-Down'),
        wellnessInsights: [
          if (activityCount > 0)
            'You have completed $activityCount wellness activit${activityCount == 1 ? 'y' : 'ies'}. Add a mood check-in to unlock emotional trend insights.'
          else
            'Complete your first mood check-in or mindful practice to generate personalized Digital Twin insights.',
        ],
        parameterTrends: stored?['parameterTrends'] as Map<String, dynamic>? ?? const {},
        isBackendConnected: isConnectedBool(isBackendConnected),
        isDemo: isDemoUser,
        wellbeingScore: min(85.0, 60.0 + activityCount * 2.5),
        wellbeingLabel: 'Awaiting Check-in',
        consistencyScore: min(100.0, activityCount * 10.0),
        consistencyLabel: activityCount > 0 ? 'Active Practices' : 'Starting Journey',
        currentEmotionalState: 'Neutral',
        emotionalTrend: 'Calibrating Baseline',
        checkinStreak: 0,
        weeklyCompletionCount: 0,
        totalCheckIns: 0,
        stressLevel: 0.35,
      );
    }

    final recentMoods = moods.take(14).toList();
    final avgIntensity =
        recentMoods.map((m) => m.intensity).reduce((a, b) => a + b) / recentMoods.length;

    // Incorporate actual logged stress ratings when present
    final ratedStress = recentMoods
        .map((m) => m.stressLevel ?? _inferStressFromMood(m.mood))
        .toList();
    final avgStressScale = ratedStress.reduce((a, b) => a + b) / ratedStress.length;
    final stressNormalized = (avgStressScale / 10.0).clamp(0.1, 0.95);

    // Blend intensity, activity engagement, and lower stress into dynamic wellbeing
    final rawWellbeing =
        (avgIntensity * 8.2) + ((10.0 - avgStressScale) * 2.0) + min(12, activityCount * 1.5);
    final wellbeing = rawWellbeing.clamp(22.0, 98.0);

    final now = DateTime.now();
    final uniqueDates = <String>{};
    final weekAgo = now.subtract(const Duration(days: 7));
    final weekDates = <String>{};

    for (final m in moods) {
      final d = m.timestamp.toIso8601String().substring(0, 10);
      uniqueDates.add(d);
      if (m.timestamp.isAfter(weekAgo)) {
        weekDates.add(d);
      }
    }
    final weeklyDays = min(7, weekDates.length);

    int streak = 0;
    var cursor = DateTime(now.year, now.month, now.day);
    if (!uniqueDates.contains(cursor.toIso8601String().substring(0, 10))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (uniqueDates.contains(cursor.toIso8601String().substring(0, 10))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    final latestMood = moods.first.mood;
    final latestStress = moods.first.stressLevel;

    // Compare recent 3 entries vs prior entries to detect trend direction
    String emotionalTrend = 'Stable';
    if (moods.length >= 4) {
      final recent3 = moods.take(3).map((e) => e.intensity).reduce((a, b) => a + b) / 3.0;
      final older = moods.skip(3).take(5).map((e) => e.intensity).reduce((a, b) => a + b) /
          min(5, moods.length - 3);
      if (recent3 - older >= 0.8 && avgStressScale < 6.5) {
        emotionalTrend = 'Improving';
      } else if (avgStressScale >= 6.5 || recent3 - older <= -0.9) {
        emotionalTrend = 'Needs Gentle Care';
      }
    } else if (avgStressScale >= 6.5) {
      emotionalTrend = 'Elevated Stress';
    }

    String wellbeingLabel = 'Balanced';
    if (wellbeing >= 80) {
      wellbeingLabel = 'Positive Space';
    } else if (wellbeing >= 65) {
      wellbeingLabel = 'Steady & Uplifted';
    } else if (wellbeing < 45) {
      wellbeingLabel = 'Reflective Care';
    }

    return DigitalTwinModel(
      userId: userId,
      syncStatus: isBackendConnected ? 'FastAPI Healthy ($aiModel)' : 'Cloud Synced',
      lastSyncTime: DateTime.now(),
      baselineStatus: 'Calibrated from ${moods.length} check-ins & $activityCount activities',
      resilienceIndex: (wellbeing / 100.0).clamp(0.3, 0.96),
      recoveryBalance:
          ((wellbeing + min(15, activityCount * 2) + min(8, gardenXP ~/ 20)) / 120.0)
              .clamp(0.35, 0.96),
      autonomicStability: (1.0 - stressNormalized * 0.45).clamp(0.35, 0.95),
      circadianPhase: DateTime.now().hour < 12
          ? 'Morning Rhythm'
          : (DateTime.now().hour < 18 ? 'Active Daylight' : 'Evening Wind-Down'),
      wellnessInsights: [
        'Latest check-in: $latestMood (intensity ${moods.first.intensity}/10${latestStress != null ? ', stress $latestStress/10' : ''}).',
        'Completed $activityCount mindful session${activityCount == 1 ? '' : 's'} ($uniqueActivityCount unique practice${uniqueActivityCount == 1 ? '' : 's'}) & nurtured $gardenPlantsCount sanctuary plant${gardenPlantsCount == 1 ? '' : 's'} ($gardenXP XP).',
        if (streak > 0)
          'Current reflection streak: $streak consecutive day${streak == 1 ? '' : 's'}.',
        if (emotionalTrend == 'Needs Gentle Care' || emotionalTrend == 'Elevated Stress')
          'Your recent stress trend looks elevated — Mindy recommends Rhythm Breathing or a 3D Garden pause.',
      ],
      parameterTrends: {
        ...?stored?['parameterTrends'] as Map<String, dynamic>?,
        'avgIntensity': double.parse(avgIntensity.toStringAsFixed(1)),
        'avgStress': double.parse(avgStressScale.toStringAsFixed(1)),
        'gardenXP': gardenXP,
        'gardenPlants': gardenPlantsCount,
        'activityCount': activityCount,
        'uniqueActivities': uniqueActivityCount,
      },
      isBackendConnected: isBackendConnected,
      isDemo: isDemoUser,
      wellbeingScore: wellbeing,
      wellbeingLabel: wellbeingLabel,
      consistencyScore: min(100.0, (weeklyDays / 7.0) * 100.0),
      consistencyLabel: weeklyDays >= 5 ? 'Consistent Habit' : 'Building Rhythm',
      currentEmotionalState: latestMood,
      emotionalTrend: emotionalTrend,
      checkinStreak: streak,
      weeklyCompletionCount: weeklyDays,
      totalCheckIns: moods.length,
      stressLevel: stressNormalized,
    );
  }

  int _inferStressFromMood(String mood) {
    switch (mood.toLowerCase()) {
      case 'stressed':
      case 'anxious':
        return 7;
      case 'sad':
        return 6;
      case 'neutral':
        return 4;
      default:
        return 2;
    }
  }

  static bool isConnectedBool(bool val) => val;

  Future<Map<String, dynamic>> getTwinTrends(String userId) =>
      _fastApiService.getTwinTrends(userId);

  Future<bool> updateTelemetry(String userId, SensorData data) =>
      _fastApiService.updateTwinWithTelemetry(userId, data);
}
