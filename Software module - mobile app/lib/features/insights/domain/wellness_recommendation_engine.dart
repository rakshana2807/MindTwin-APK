import 'dart:math';
import '../../activities/domain/activity_models.dart';
import '../../digital_twin/domain/digital_twin_model.dart';
import '../../garden/domain/garden_models.dart';
import '../../mood_tracking/domain/mood_entry_model.dart';
import '../../wearable/domain/sensor_data_model.dart';

class WellnessRecommendation {
  final String category;
  final String observation;
  final String evidence;
  final String nextStep;

  const WellnessRecommendation({
    required this.category,
    required this.observation,
    required this.evidence,
    required this.nextStep,
  });

  String format() => '[$category] $observation ($evidence). $nextStep';
}

class WellnessRecommendationEngine {
  /// Generates 1–5 genuinely data-driven recommendations from the user's actual
  /// recorded mood, stress, check-in consistency, activities, Digital Garden,
  /// and available biometric sensor records.
  static List<WellnessRecommendation> generateStructured({
    required String reportType,
    required List<MoodEntry> periodMoods,
    required List<MoodEntry> previousPeriodMoods,
    required List<ActivityCompletionRecord> periodActivities,
    required List<ActivityCompletionRecord> allActivities,
    required List<SensorData> periodSensors,
    required int gardenXP,
    required int gardenPlantsCount,
    DigitalGardenState? garden,
    DigitalTwinModel? twin,
    DateTime? referenceNow,
  }) {
    final now = referenceNow ?? DateTime.now();
    final recs = <WellnessRecommendation>[];
    final usedCategories = <String>{};

    void addUnique(WellnessRecommendation rec) {
      if (usedCategories.add(rec.category)) {
        recs.add(rec);
      }
    }

    // Sort chronologically descending (newest first) for consistent analysis
    final moodsDesc = [...periodMoods]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final prevMoodsDesc = [...previousPeriodMoods]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // 1. STRESS PATTERNS
    final stressEntries = moodsDesc
        .where((m) => m.stressLevel != null && m.stressLevel! > 0)
        .toList();
    if (stressEntries.length >= 2) {
      final levels = stressEntries.map((m) => m.stressLevel!).toList();
      final avgStress = levels.reduce((a, b) => a + b) / levels.length;
      final highStress = levels.reduce(max);
      final lowStress = levels.reduce(min);
      final elevatedCount = levels.where((v) => v >= 7).length;

      String trendNote = '';
      if (levels.length >= 4) {
        final mid = levels.length ~/ 2;
        final recentHalf = levels.sublist(0, mid);
        final earlierHalf = levels.sublist(mid);
        final recentAvg =
            recentHalf.reduce((a, b) => a + b) / recentHalf.length;
        final earlierAvg =
            earlierHalf.reduce((a, b) => a + b) / earlierHalf.length;
        final delta = recentAvg - earlierAvg;
        if (delta >= 1.2) {
          trendNote =
              ', rising by ${delta.toStringAsFixed(1)} points in your latest entries';
        } else if (delta <= -1.2) {
          trendNote =
              ', easing by ${delta.abs().toStringAsFixed(1)} points in your latest entries';
        }
      } else {
        final prevStress = prevMoodsDesc
            .where((m) => m.stressLevel != null && m.stressLevel! > 0)
            .map((m) => m.stressLevel!)
            .toList();
        if (prevStress.length >= 2) {
          final prevAvg =
              prevStress.reduce((a, b) => a + b) / prevStress.length;
          final delta = avgStress - prevAvg;
          if (delta.abs() >= 1.0) {
            trendNote = delta > 0
                ? ', up from ${prevAvg.toStringAsFixed(1)}/10 in the prior period'
                : ', down from ${prevAvg.toStringAsFixed(1)}/10 in the prior period';
          }
        }
      }

      final evidence =
          'Avg ${avgStress.toStringAsFixed(1)}/10, range $lowStress-$highStress/10 across ${stressEntries.length} ratings'
          '${elevatedCount > 0 ? ", $elevatedCount elevated (>=7)" : ""}$trendNote';

      if (avgStress >= 6.5 || elevatedCount >= 2) {
        final suggested = _pickUnexploredActivity(
          periodActivities: periodActivities,
          preferredIds: const [
            'calm-flow',
            'focus-meditation',
            'mindful-bubble-pop',
          ],
        );
        addUnique(WellnessRecommendation(
          category: 'Stress Patterns',
          observation:
              'Your recorded stress levels have been elevated during this $reportType window',
          evidence: evidence,
          nextStep:
              'Try a short ${suggested.title} session or schedule a 5-minute pause between demanding tasks.',
        ));
      } else if (highStress - lowStress >= 4) {
        addUnique(WellnessRecommendation(
          category: 'Stress Patterns',
          observation:
              'Your stress ratings shifted noticeably across check-ins',
          evidence: evidence,
          nextStep:
              'Add a brief note on high-stress check-ins to spot which routines or times of day trigger spikes.',
        ));
      } else {
        addUnique(WellnessRecommendation(
          category: 'Stress Patterns',
          observation:
              'Your recorded stress levels remained within a steady range',
          evidence: evidence,
          nextStep:
              'Keep noting stress ratings alongside your mood so you can catch shifts early.',
        ));
      }
    } else if (moodsDesc.isNotEmpty) {
      addUnique(WellnessRecommendation(
        category: 'Stress Patterns',
        observation:
            'There are not enough stress ratings yet to map a stress trend',
        evidence:
            '${stressEntries.length} stress rating(s) logged across ${moodsDesc.length} check-in(s)',
        nextStep:
            'Adjust the stress slider on at least 2 check-ins to unlock average, peak, and trend insights.',
      ));
    }

    // 2. MOOD PATTERNS
    if (moodsDesc.length >= 2) {
      final freq = <String, int>{};
      for (final m in moodsDesc) {
        freq[m.mood] = (freq[m.mood] ?? 0) + 1;
      }
      final sortedMoods = freq.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topMood = sortedMoods.first.key;
      final topCount = sortedMoods.first.value;
      final avgIntensity =
          moodsDesc.map((m) => m.intensity).reduce((a, b) => a + b) /
              moodsDesc.length;

      String comparison = '';
      if (prevMoodsDesc.length >= 2) {
        final prevFreq = <String, int>{};
        for (final m in prevMoodsDesc) {
          prevFreq[m.mood] = (prevFreq[m.mood] ?? 0) + 1;
        }
        final prevSorted = prevFreq.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final prevTop = prevSorted.first.key;
        final prevAvgInt =
            prevMoodsDesc.map((m) => m.intensity).reduce((a, b) => a + b) /
                prevMoodsDesc.length;
        if (prevTop != topMood) {
          comparison = '; shifted from prior dominant mood ($prevTop)';
        } else if ((avgIntensity - prevAvgInt).abs() >= 1.0) {
          final dir = avgIntensity > prevAvgInt ? 'higher' : 'lower';
          comparison =
              '; intensity is $dir than prior ${prevAvgInt.toStringAsFixed(1)}/10';
        }
      }

      final evidence =
          '$topMood appeared in $topCount of ${moodsDesc.length} check-ins, avg intensity ${avgIntensity.toStringAsFixed(1)}/10$comparison';
      final isChallenging =
          topMood == 'Sad' || topMood == 'Anxious' || topMood == 'Stressed';
      final suggested = _pickUnexploredActivity(
        periodActivities: periodActivities,
        preferredIds: isChallenging
            ? const [
                'constructive-reframe',
                'reflective-journaling',
                'calm-flow',
              ]
            : const [
                'reflective-journaling',
                'cloud-drawing',
                'focus-meditation',
              ],
      );

      addUnique(WellnessRecommendation(
        category: 'Mood Patterns',
        observation: isChallenging
            ? '$topMood was your most frequent logged mood in this period'
            : '$topMood was your most consistent mood across recorded check-ins',
        evidence: evidence,
        nextStep: isChallenging
            ? 'Consider using ${suggested.title} to unpack what felt heaviest without pressure to force positivity.'
            : 'Capture a quick reflection in ${suggested.title} to note what supported this state.',
      ));
    } else if (moodsDesc.length == 1) {
      final only = moodsDesc.first;
      addUnique(WellnessRecommendation(
        category: 'Mood Patterns',
        observation:
            'Only one check-in is available for this $reportType period, which is too limited for a mood pattern',
        evidence: '1 logged check-in (${only.mood}, intensity ${only.intensity}/10)',
        nextStep:
            'Log 2 to 3 more mood check-ins across different times of day to reveal reliable mood patterns.',
      ));
    }

    // 3. WELLNESS ACTIVITIES
    if (periodActivities.isEmpty) {
      final suggested = _pickUnexploredActivity(
        periodActivities: allActivities,
        preferredIds: const [
          'focus-meditation',
          'calm-flow',
          'mindful-bubble-pop',
          'reflective-journaling',
        ],
      );
      addUnique(WellnessRecommendation(
        category: 'Wellness Activities',
        observation:
            'No wellness practices were completed in this $reportType period',
        evidence:
            '0 practices in this period${allActivities.isNotEmpty ? " (${allActivities.length} total in prior history)" : ""}',
        nextStep:
            'Try an unexplored activity like ${suggested.title} from Practices for a quick, low-effort reset.',
      ));
    } else {
      final uniqueActs =
          periodActivities.map((a) => a.activityId).toSet();
      final actFreq = <String, int>{};
      for (final a in periodActivities) {
        actFreq[a.activityTitle] = (actFreq[a.activityTitle] ?? 0) + 1;
      }
      final topAct = (actFreq.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value)))
          .first;
      final unexplored = _pickUnexploredActivity(
        periodActivities: periodActivities,
        preferredIds: const [
          'constructive-reframe',
          'reflective-journaling',
          'focus-meditation',
          'calm-flow',
          'pattern-architect',
        ],
      );
      addUnique(WellnessRecommendation(
        category: 'Wellness Activities',
        observation: uniqueActs.length == 1
            ? 'You stayed active with ${topAct.key} and can broaden variety next'
            : 'You engaged with a varied mix of wellness practices',
        evidence:
            '${periodActivities.length} completed practice(s) across ${uniqueActs.length} distinct activity type(s), most frequent: ${topAct.key} (${topAct.value}x)',
        nextStep:
            'If you want something fresh next, explore ${unexplored.title} which you have not logged in this period.',
      ));
    }

    // 4. DIGITAL GARDEN (exact match with dashboard XP & plant count)
    final plantsCount = garden?.plants.length ?? gardenPlantsCount;
    final xp = garden?.lifetimeGardenXP ?? gardenXP;
    if (garden != null || xp > 0 || plantsCount > 0) {
      final stateLabel = switch (garden?.wellbeingState) {
        GardenWellbeingState.flourishing => 'Flourishing',
        GardenWellbeingState.balanced => 'Balanced',
        GardenWellbeingState.wilting => 'Wilting',
        GardenWellbeingState.severelyWilted => 'Severely Wilted',
        null => null,
      };
      final waters = garden?.totalWaterCount ?? 0;
      final evidence = '$xp Sanctuary XP, $plantsCount plant(s)'
          '${waters > 0 ? ", $waters watering(s)" : ""}'
          '${stateLabel != null ? ", garden state: $stateLabel" : ""}';
      addUnique(WellnessRecommendation(
        category: 'Digital Garden',
        observation: plantsCount == 0
            ? 'Your Digital Garden has no planted flowers yet'
            : 'Your Digital Garden reflects your recorded Sanctuary progress',
        evidence: evidence,
        nextStep: plantsCount == 0
            ? 'Open the Garden tab to plant your first flower and connect it with your check-ins.'
            : 'Visit your Garden to water your plants or add a new species with your $xp XP.',
      ));
    }

    // 5. PHYSIOLOGICAL BIOMETRICS (strictly from valid sensors; no filler when absent)
    final validHrs = <double>[
      for (final s in periodSensors)
        if (s.heartRate != null && s.heartRate! > 0) s.heartRate!,
    ];
    final validSpo2 = <double>[
      for (final s in periodSensors)
        if (s.spo2 != null && s.spo2! > 0) s.spo2!,
    ];
    final validSteps = <int>[
      for (final s in periodSensors)
        if (s.steps != null && s.steps! > 0) s.steps!,
    ];

    if (validHrs.isNotEmpty || validSpo2.isNotEmpty || validSteps.isNotEmpty) {
      final parts = <String>[];
      if (validHrs.isNotEmpty) {
        final avgHr = validHrs.reduce((a, b) => a + b) / validHrs.length;
        parts.add(
            'avg HR ${avgHr.toStringAsFixed(1)} bpm (${validHrs.length} readings)');
      }
      if (validSpo2.isNotEmpty) {
        final avgSp = validSpo2.reduce((a, b) => a + b) / validSpo2.length;
        parts.add('avg SpO2 ${avgSp.toStringAsFixed(1)}%');
      }
      if (validSteps.isNotEmpty) {
        parts.add('${validSteps.reduce(max)} tracked steps');
      }
      addUnique(WellnessRecommendation(
        category: 'Physiological Biometrics',
        observation:
            'Observed wearable telemetry is included in this $reportType summary',
        evidence: parts.join(', '),
        nextStep:
            'Review these trends alongside your mood and rest notes for context.',
      ));
    }

    // 6. CHECK-IN CONSISTENCY
    final uniqueDays = moodsDesc
        .map((m) => DateTime(m.timestamp.year, m.timestamp.month, m.timestamp.day))
        .toSet()
        .length;
    final streak = twin?.checkinStreak ?? 0;
    if (moodsDesc.isEmpty) {
      addUnique(WellnessRecommendation(
        category: 'Check-in Consistency',
        observation:
            'No mood check-ins were recorded in this $reportType period yet',
        evidence: '0 check-ins logged${streak > 0 ? ", $streak-day prior streak" : ""}',
        nextStep:
            'Record one quick mood and stress check-in today so your report reflects your actual day.',
      ));
    } else if (reportType == 'Weekly' || reportType == 'Monthly') {
      final expectedDays = reportType == 'Weekly' ? 7 : 30;
      final gapDays = max(0, expectedDays - uniqueDays);
      addUnique(WellnessRecommendation(
        category: 'Check-in Consistency',
        observation: uniqueDays >= (reportType == 'Weekly' ? 4 : 10)
            ? 'You built steady check-in coverage across this $reportType window'
            : 'There are several unlogged days in this $reportType window',
        evidence:
            '${moodsDesc.length} check-in(s) across $uniqueDays of $expectedDays days ($gapDays day gap${streak > 0 ? ", $streak-day streak" : ""})',
        nextStep: uniqueDays >= (reportType == 'Weekly' ? 4 : 10)
            ? 'Keep your once-daily check-in rhythm to maintain uninterrupted trend accuracy.'
            : 'Enable a gentle daily reminder in Profile Settings to reduce multi-day gaps.',
      ));
    } else if (streak >= 2 || moodsDesc.length >= 2) {
      addUnique(WellnessRecommendation(
        category: 'Check-in Consistency',
        observation:
            'Your check-ins are building a consistent daily reflection habit',
        evidence:
            '${moodsDesc.length} check-in(s) today${streak > 0 ? ", $streak-day reflection streak" : ""}',
        nextStep:
            'Checking in at a similar morning or evening hour helps make day-to-day comparisons clearer.',
      ));
    }

    if (validHrs.isEmpty &&
        validSpo2.isEmpty &&
        validSteps.isEmpty &&
        recs.length < 3 &&
        now.year > 2000) {
      addUnique(const WellnessRecommendation(
        category: 'Data Completeness',
        observation:
            'No wearable sensor readings were recorded for this period',
        evidence: '0 valid heart rate, SpO2, or EDA samples',
        nextStep:
            'Biometric metrics stay blank until you sync an ESP32 wearable under Vitals.',
      ));
    }

    return recs.take(5).toList();
  }

  static List<String> generateFormatted({
    required String reportType,
    required List<MoodEntry> periodMoods,
    required List<MoodEntry> previousPeriodMoods,
    required List<ActivityCompletionRecord> periodActivities,
    required List<ActivityCompletionRecord> allActivities,
    required List<SensorData> periodSensors,
    required int gardenXP,
    required int gardenPlantsCount,
    DigitalGardenState? garden,
    DigitalTwinModel? twin,
    DateTime? referenceNow,
  }) {
    return generateStructured(
      reportType: reportType,
      periodMoods: periodMoods,
      previousPeriodMoods: previousPeriodMoods,
      periodActivities: periodActivities,
      allActivities: allActivities,
      periodSensors: periodSensors,
      gardenXP: gardenXP,
      gardenPlantsCount: gardenPlantsCount,
      garden: garden,
      twin: twin,
      referenceNow: referenceNow,
    ).map((r) => r.format()).toList();
  }

  static ActivityItem _pickUnexploredActivity({
    required List<ActivityCompletionRecord> periodActivities,
    required List<String> preferredIds,
  }) {
    final completedIds = periodActivities.map((a) => a.activityId).toSet();
    for (final id in preferredIds) {
      if (!completedIds.contains(id)) {
        final match = activityCatalog.where((a) => a.id == id);
        if (match.isNotEmpty) return match.first;
      }
    }
    for (final item in activityCatalog) {
      if (!completedIds.contains(item.id)) return item;
    }
    return activityCatalog.first;
  }
}
