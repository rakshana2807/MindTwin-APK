class WellnessReportModel {
  final String id;
  final String type; // 'Daily', 'Weekly', 'Monthly'
  final String dateRange;
  final double averageHeartRate;
  final double averageSpo2;
  final double averageEda;
  final String dominantMood;
  final int averageMoodIntensity;
  final int totalSteps;
  final List<String> recommendations;
  final List<double> hrTrendData;
  final List<double> moodTrendData;
  final List<double> activityTrendData;
  final int moodCheckInsCount;
  final int activitiesCompletedCount;
  final int gardenXP;
  final int gardenPlantsCount;
  final bool hasLiveSensors;

  const WellnessReportModel({
    required this.id,
    required this.type,
    required this.dateRange,
    required this.averageHeartRate,
    required this.averageSpo2,
    required this.averageEda,
    required this.dominantMood,
    required this.averageMoodIntensity,
    required this.totalSteps,
    required this.recommendations,
    required this.hrTrendData,
    required this.moodTrendData,
    required this.activityTrendData,
    this.moodCheckInsCount = 0,
    this.activitiesCompletedCount = 0,
    this.gardenXP = 0,
    this.gardenPlantsCount = 0,
    this.hasLiveSensors = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'dateRange': dateRange,
      'averageHeartRate': averageHeartRate,
      'averageSpo2': averageSpo2,
      'averageEda': averageEda,
      'dominantMood': dominantMood,
      'averageMoodIntensity': averageMoodIntensity,
      'totalSteps': totalSteps,
      'recommendations': recommendations,
      'hrTrendData': hrTrendData,
      'moodTrendData': moodTrendData,
      'activityTrendData': activityTrendData,
      'moodCheckInsCount': moodCheckInsCount,
      'activitiesCompletedCount': activitiesCompletedCount,
      'gardenXP': gardenXP,
      'gardenPlantsCount': gardenPlantsCount,
      'hasLiveSensors': hasLiveSensors,
    };
  }

  factory WellnessReportModel.fromMap(Map<String, dynamic> map) {
    return WellnessReportModel(
      id: map['id']?.toString() ?? 'rep_custom',
      type: map['type']?.toString() ?? 'Weekly',
      dateRange: map['dateRange']?.toString() ?? 'Current Period',
      averageHeartRate: (map['averageHeartRate'] as num?)?.toDouble() ?? 0.0,
      averageSpo2: (map['averageSpo2'] as num?)?.toDouble() ?? 0.0,
      averageEda: (map['averageEda'] as num?)?.toDouble() ?? 0.0,
      dominantMood: map['dominantMood']?.toString() ?? 'No entries yet',
      averageMoodIntensity: (map['averageMoodIntensity'] as num?)?.toInt() ?? 0,
      totalSteps: (map['totalSteps'] as num?)?.toInt() ?? 0,
      recommendations: (map['recommendations'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      hrTrendData: (map['hrTrendData'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          const [],
      moodTrendData: (map['moodTrendData'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          const [],
      activityTrendData: (map['activityTrendData'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          const [],
      moodCheckInsCount: (map['moodCheckInsCount'] as num?)?.toInt() ?? 0,
      activitiesCompletedCount:
          (map['activitiesCompletedCount'] as num?)?.toInt() ?? 0,
      gardenXP: (map['gardenXP'] as num?)?.toInt() ?? 0,
      gardenPlantsCount: (map['gardenPlantsCount'] as num?)?.toInt() ?? 0,
      hasLiveSensors: map['hasLiveSensors'] as bool? ?? false,
    );
  }

  static WellnessReportModel demoReport(String type) {
    if (type == 'Daily') {
      return const WellnessReportModel(
        id: 'rep_daily_today',
        type: 'Daily',
        dateRange: 'Today (Demo Preview)',
        averageHeartRate: 72.4,
        averageSpo2: 98.2,
        averageEda: 3.6,
        dominantMood: 'Calm',
        averageMoodIntensity: 7,
        totalSteps: 6420,
        moodCheckInsCount: 2,
        activitiesCompletedCount: 2,
        gardenXP: 45,
        gardenPlantsCount: 3,
        hasLiveSensors: false,
        recommendations: [
          'Hydration check: Drinking a glass of water now supports sustained cognitive focus.',
          'Try a 4-7-8 breathing exercise with Mindy before your evening transition.',
          'Maintain regular sleep onset timing tonight to preserve circadian consistency.',
        ],
        hrTrendData: [68, 70, 74, 82, 76, 73, 71, 69],
        moodTrendData: [7, 8, 6, 7, 8],
        activityTrendData: [450, 920, 1400, 2200, 3100, 4800, 6420],
      );
    } else if (type == 'Weekly') {
      return const WellnessReportModel(
        id: 'rep_weekly_current',
        type: 'Weekly',
        dateRange: 'Past 7 Days (Demo Preview)',
        averageHeartRate: 70.8,
        averageSpo2: 98.4,
        averageEda: 3.8,
        dominantMood: 'Calm & Happy',
        averageMoodIntensity: 8,
        totalSteps: 48900,
        moodCheckInsCount: 6,
        activitiesCompletedCount: 5,
        gardenXP: 110,
        gardenPlantsCount: 3,
        hasLiveSensors: false,
        recommendations: [
          'Your autonomic baseline stabilized effectively following mid-week physical activity.',
          'Mood check-in frequency is high (6/7 days logged) – excellent self-awareness habit.',
          'Consider scheduling brief 10-minute breaks during peak work hours (2 PM – 4 PM).',
        ],
        hrTrendData: [71, 69, 73, 75, 70, 68, 70],
        moodTrendData: [8, 9, 6, 5, 7, 8, 8],
        activityTrendData: [6800, 7400, 5900, 8300, 7100, 6500, 6900],
      );
    } else {
      return const WellnessReportModel(
        id: 'rep_monthly_current',
        type: 'Monthly',
        dateRange: 'Past 30 Days (Demo Preview)',
        averageHeartRate: 71.2,
        averageSpo2: 98.3,
        averageEda: 3.7,
        dominantMood: 'Calm',
        averageMoodIntensity: 7,
        totalSteps: 215400,
        moodCheckInsCount: 18,
        activitiesCompletedCount: 14,
        gardenXP: 240,
        gardenPlantsCount: 4,
        hasLiveSensors: false,
        recommendations: [
          'Month-over-month stress resilience markers improved by ~12% relative to personal baseline.',
          'Consistent evening wind-down routines strongly correlate with your highest reported mood scores.',
          'Continue utilizing Mindy\'s grounding techniques whenever workday intensity rises.',
        ],
        hrTrendData: [72, 70, 73, 69, 71, 70, 68, 72, 71, 69],
        moodTrendData: [7, 8, 6, 7, 8, 9, 7, 8, 7, 8],
        activityTrendData: [7100, 6800, 7400, 8100, 6900, 7300, 7900, 7500, 7200, 8000],
      );
    }
  }
}

