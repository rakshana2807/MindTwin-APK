class DigitalTwinModel {
  final String userId;
  final String syncStatus; // 'Synchronized', 'Syncing', 'Offline Baseline'
  final DateTime lastSyncTime;
  final String baselineStatus; // 'Calibrated (7-Day Baseline Established)'
  final double resilienceIndex; // 0.0 to 1.0 (adaptive wellness balance indicator)
  final double recoveryBalance; // 0.0 to 1.0
  final double autonomicStability; // 0.0 to 1.0 (from EDA & HR rhythm)
  final String circadianPhase; // 'Peak Alertness', 'Evening Winddown', etc.
  final List<String> wellnessInsights;
  final Map<String, dynamic> parameterTrends;
  final bool isBackendConnected;
  final bool isDemo;

  // Longitudinal & Affective Digital Twin metrics matching website twinService:
  final double wellbeingScore; // 0 to 100
  final String wellbeingLabel; // 'Positive Space', 'Steady & Uplifted', 'Balanced', 'Strain Present', 'Reflective Care'
  final double consistencyScore; // 0 to 100
  final String consistencyLabel;
  final String currentEmotionalState; // 'Good', 'Neutral', 'Low', 'Very Good'
  final String emotionalTrend; // 'Improving', 'Stable', 'Fluctuating', 'Needs Care'
  final int checkinStreak; // Consecutive days
  final int weeklyCompletionCount; // 0 to 7
  final int totalCheckIns;
  final double stressLevel; // 0.0 to 1.0

  const DigitalTwinModel({
    required this.userId,
    required this.syncStatus,
    required this.lastSyncTime,
    required this.baselineStatus,
    required this.resilienceIndex,
    required this.recoveryBalance,
    required this.autonomicStability,
    required this.circadianPhase,
    required this.wellnessInsights,
    required this.parameterTrends,
    this.isBackendConnected = false,
    this.isDemo = true,
    this.wellbeingScore = 78.0,
    this.wellbeingLabel = 'Steady & Uplifted',
    this.consistencyScore = 85.0,
    this.consistencyLabel = 'Consistent Habit',
    this.currentEmotionalState = 'Good',
    this.emotionalTrend = 'Improving',
    this.checkinStreak = 4,
    this.weeklyCompletionCount = 5,
    this.totalCheckIns = 12,
    this.stressLevel = 0.28,
  });

  DigitalTwinModel copyWith({
    String? userId,
    String? syncStatus,
    DateTime? lastSyncTime,
    String? baselineStatus,
    double? resilienceIndex,
    double? recoveryBalance,
    double? autonomicStability,
    String? circadianPhase,
    List<String>? wellnessInsights,
    Map<String, dynamic>? parameterTrends,
    bool? isBackendConnected,
    bool? isDemo,
    double? wellbeingScore,
    String? wellbeingLabel,
    double? consistencyScore,
    String? consistencyLabel,
    String? currentEmotionalState,
    String? emotionalTrend,
    int? checkinStreak,
    int? weeklyCompletionCount,
    int? totalCheckIns,
    double? stressLevel,
  }) {
    return DigitalTwinModel(
      userId: userId ?? this.userId,
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      baselineStatus: baselineStatus ?? this.baselineStatus,
      resilienceIndex: resilienceIndex ?? this.resilienceIndex,
      recoveryBalance: recoveryBalance ?? this.recoveryBalance,
      autonomicStability: autonomicStability ?? this.autonomicStability,
      circadianPhase: circadianPhase ?? this.circadianPhase,
      wellnessInsights: wellnessInsights ?? this.wellnessInsights,
      parameterTrends: parameterTrends ?? this.parameterTrends,
      isBackendConnected: isBackendConnected ?? this.isBackendConnected,
      isDemo: isDemo ?? this.isDemo,
      wellbeingScore: wellbeingScore ?? this.wellbeingScore,
      wellbeingLabel: wellbeingLabel ?? this.wellbeingLabel,
      consistencyScore: consistencyScore ?? this.consistencyScore,
      consistencyLabel: consistencyLabel ?? this.consistencyLabel,
      currentEmotionalState: currentEmotionalState ?? this.currentEmotionalState,
      emotionalTrend: emotionalTrend ?? this.emotionalTrend,
      checkinStreak: checkinStreak ?? this.checkinStreak,
      weeklyCompletionCount: weeklyCompletionCount ?? this.weeklyCompletionCount,
      totalCheckIns: totalCheckIns ?? this.totalCheckIns,
      stressLevel: stressLevel ?? this.stressLevel,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'syncStatus': syncStatus,
      'lastSyncTime': lastSyncTime.toIso8601String(),
      'baselineStatus': baselineStatus,
      'resilienceIndex': resilienceIndex,
      'recoveryBalance': recoveryBalance,
      'autonomicStability': autonomicStability,
      'circadianPhase': circadianPhase,
      'wellnessInsights': wellnessInsights,
      'parameterTrends': parameterTrends,
      'isBackendConnected': isBackendConnected,
      'isDemo': isDemo,
      'wellbeingScore': wellbeingScore,
      'wellbeingLabel': wellbeingLabel,
      'consistencyScore': consistencyScore,
      'consistencyLabel': consistencyLabel,
      'currentEmotionalState': currentEmotionalState,
      'emotionalTrend': emotionalTrend,
      'checkinStreak': checkinStreak,
      'weeklyCompletionCount': weeklyCompletionCount,
      'totalCheckIns': totalCheckIns,
      'stressLevel': stressLevel,
    };
  }

  factory DigitalTwinModel.fromMap(Map<String, dynamic> map) {
    return DigitalTwinModel(
      userId: map['userId'] ?? '',
      syncStatus: map['syncStatus'] ?? 'Offline Baseline',
      lastSyncTime: map['lastSyncTime'] != null
          ? DateTime.tryParse(map['lastSyncTime']) ?? DateTime.now()
          : DateTime.now(),
      baselineStatus: map['baselineStatus'] ?? 'Standard Baseline',
      resilienceIndex: (map['resilienceIndex'] as num?)?.toDouble() ?? 0.78,
      recoveryBalance: (map['recoveryBalance'] as num?)?.toDouble() ?? 0.82,
      autonomicStability:
          (map['autonomicStability'] as num?)?.toDouble() ?? 0.75,
      circadianPhase: map['circadianPhase'] ?? 'Active Daylight',
      wellnessInsights: (map['wellnessInsights'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      parameterTrends: (map['parameterTrends'] as Map<String, dynamic>?) ?? {},
      isBackendConnected: map['isBackendConnected'] ?? false,
      isDemo: map['isDemo'] ?? true,
      wellbeingScore: (map['wellbeingScore'] as num?)?.toDouble() ?? 78.0,
      wellbeingLabel: map['wellbeingLabel'] ?? 'Steady & Uplifted',
      consistencyScore: (map['consistencyScore'] as num?)?.toDouble() ?? 85.0,
      consistencyLabel: map['consistencyLabel'] ?? 'Consistent Habit',
      currentEmotionalState: map['currentEmotionalState'] ?? 'Good',
      emotionalTrend: map['emotionalTrend'] ?? 'Improving',
      checkinStreak: (map['checkinStreak'] as num?)?.toInt() ?? 4,
      weeklyCompletionCount: (map['weeklyCompletionCount'] as num?)?.toInt() ?? 5,
      totalCheckIns: (map['totalCheckIns'] as num?)?.toInt() ?? 12,
      stressLevel: (map['stressLevel'] as num?)?.toDouble() ?? 0.28,
    );
  }

  static DigitalTwinModel demoModel(String userId) {
    return DigitalTwinModel(
      userId: userId,
      syncStatus: 'Simulated Baseline Synced',
      lastSyncTime: DateTime.now().subtract(const Duration(minutes: 8)),
      baselineStatus: 'Calibrated: 7-Day Physiological Rhythm Active',
      resilienceIndex: 0.84, // 84% Adaptive Wellness Balance
      recoveryBalance: 0.79, // 79% Recovery State
      autonomicStability: 0.82, // 82% Autonomic Harmony (EDA/HR stability)
      circadianPhase: 'Post-Noon Optimal Focus',
      wellnessInsights: [
        'Autonomic stability has shown consistent improvement over the past 3 days during morning hours.',
        'Midday EDA peaks suggest temporary cognitive workload spikes; consider taking a 5-minute deep breathing break.',
        'Resting heart rate trends remain comfortably aligned with your established personal baseline.',
      ],
      parameterTrends: {
        'restingHr': [68, 70, 72, 69, 71, 68, 70],
        'edaTrend': [3.8, 4.1, 3.9, 4.3, 3.6, 3.5, 3.4],
        'activityDailySteps': [6400, 7100, 5800, 8200, 7400, 6900, 8100],
      },
      isBackendConnected: false,
      isDemo: true,
      wellbeingScore: 78.0,
      wellbeingLabel: 'Steady & Uplifted',
      consistencyScore: 85.0,
      consistencyLabel: 'Consistent Habit',
      currentEmotionalState: 'Good',
      emotionalTrend: 'Improving',
      checkinStreak: 4,
      weeklyCompletionCount: 5,
      totalCheckIns: 12,
      stressLevel: 0.28,
    );
  }
}
