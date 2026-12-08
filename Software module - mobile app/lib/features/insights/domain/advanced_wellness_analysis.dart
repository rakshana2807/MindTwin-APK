import 'package:intl/intl.dart';
import '../../activities/domain/activity_models.dart';
import '../../mood_tracking/domain/mood_entry_model.dart';
import '../../video_checkins/domain/video_checkin_model.dart';

class UnifiedCheckinEvent {
  final String id;
  final DateTime timestamp;
  final String? mood;
  final int? stressLevel;
  final int? intensity;
  final String? writtenReflection;
  final String? consentedTranscript;
  final List<String> tags;
  final bool isVideoCheckin;

  const UnifiedCheckinEvent({
    required this.id,
    required this.timestamp,
    this.mood,
    this.stressLevel,
    this.intensity,
    this.writtenReflection,
    this.consentedTranscript,
    this.tags = const [],
    this.isVideoCheckin = false,
  });

  bool get hasSelfReportedMood => mood != null && mood!.trim().isNotEmpty;
}

class PeriodTrendPoint {
  final String label;
  final DateTime date;
  final int checkInCount;
  final int activityCount;
  final double? avgStress;
  final double? avgMoodScore;

  const PeriodTrendPoint({
    required this.label,
    required this.date,
    required this.checkInCount,
    required this.activityCount,
    this.avgStress,
    this.avgMoodScore,
  });
}

class DailyWellnessAnalysis {
  final int checkInCount;
  final String? mostFrequentMood;
  final double? averageStress;
  final List<String> intradayMoodChanges;
  final List<String> completedActivityTitles;
  final String summaryText;

  const DailyWellnessAnalysis({
    required this.checkInCount,
    this.mostFrequentMood,
    this.averageStress,
    this.intradayMoodChanges = const [],
    this.completedActivityTitles = const [],
    required this.summaryText,
  });
}

class WeeklyWellnessAnalysis {
  final int checkInCount;
  final int previousWeekCheckInCount;
  final int activeDays;
  final Map<String, int> moodCounts;
  final List<String> topMoods;
  final double? averageStress;
  final double? stressDeltaVsPreviousWeek;
  final int completedActivitiesCount;
  final int previousWeekActivitiesCount;
  final List<PeriodTrendPoint> dailyTrend;
  final bool hasEnoughComparisonData;
  final String comparisonSummary;
  final List<String> recommendations;

  const WeeklyWellnessAnalysis({
    required this.checkInCount,
    required this.previousWeekCheckInCount,
    required this.activeDays,
    required this.moodCounts,
    required this.topMoods,
    this.averageStress,
    this.stressDeltaVsPreviousWeek,
    required this.completedActivitiesCount,
    required this.previousWeekActivitiesCount,
    required this.dailyTrend,
    required this.hasEnoughComparisonData,
    required this.comparisonSummary,
    required this.recommendations,
  });
}

class MonthlyWellnessAnalysis {
  final int checkInCount;
  final int activeDays;
  final int activitiesCount;
  final double? averageStress;
  final List<PeriodTrendPoint> weeklySegments;
  final String? positivePeriodLabel;
  final String? difficultPeriodLabel;
  final String progressSummary;
  final String monthlySummary;

  const MonthlyWellnessAnalysis({
    required this.checkInCount,
    required this.activeDays,
    required this.activitiesCount,
    this.averageStress,
    required this.weeklySegments,
    this.positivePeriodLabel,
    this.difficultPeriodLabel,
    required this.progressSummary,
    required this.monthlySummary,
  });
}

class MindyAnalysisContext {
  final String? dominantMood;
  final double? averageStress;
  final int checkInsLast7Days;
  final int consistencyDaysLast7;
  final int activitiesLast7Days;
  final String? primaryObservation;
  final List<String> consentedReflections;
  final String? suggestedActivityId;
  final String? suggestedActivityTitle;

  const MindyAnalysisContext({
    this.dominantMood,
    this.averageStress,
    required this.checkInsLast7Days,
    required this.consistencyDaysLast7,
    required this.activitiesLast7Days,
    this.primaryObservation,
    this.consentedReflections = const [],
    this.suggestedActivityId,
    this.suggestedActivityTitle,
  });

  Map<String, dynamic> toVitalsPayload() => {
        if (dominantMood != null) 'dominantMood': dominantMood,
        if (averageStress != null)
          'averageStress7d': double.parse(averageStress!.toStringAsFixed(1)),
        'checkInsLast7Days': checkInsLast7Days,
        'consistencyDaysLast7': consistencyDaysLast7,
        'activitiesLast7Days': activitiesLast7Days,
        if (primaryObservation != null)
          'analysisObservation': primaryObservation,
        if (consentedReflections.isNotEmpty)
          'consentedReflections': consentedReflections,
        if (suggestedActivityId != null)
          'suggestedActivityId': suggestedActivityId,
        if (suggestedActivityTitle != null)
          'suggestedActivityTitle': suggestedActivityTitle,
      };
}

class AdvancedWellnessAnalysis {
  final List<UnifiedCheckinEvent> unifiedTimeline;
  final DailyWellnessAnalysis daily;
  final WeeklyWellnessAnalysis weekly;
  final MonthlyWellnessAnalysis monthly;
  final List<String> personalizedInsights;
  final MindyAnalysisContext mindyContext;

  const AdvancedWellnessAnalysis({
    required this.unifiedTimeline,
    required this.daily,
    required this.weekly,
    required this.monthly,
    required this.personalizedInsights,
    required this.mindyContext,
  });

  static double? _moodValenceScore(UnifiedCheckinEvent e) {
    if (e.intensity != null) return e.intensity!.toDouble();
    final m = e.mood?.toLowerCase() ?? '';
    switch (m) {
      case 'happy':
        return 8.5;
      case 'calm':
        return 8.0;
      case 'neutral':
        return 6.0;
      case 'stressed':
        return 4.0;
      case 'anxious':
        return 3.5;
      case 'sad':
        return 3.5;
      default:
        return null;
    }
  }

  static String _dayKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  static String _timeOfDayLabel(DateTime dt) {
    if (dt.hour < 12) return 'Morning';
    if (dt.hour < 17) return 'Afternoon';
    return 'Evening';
  }

  /// Derives Daily, Weekly, Monthly analytics and cautious insights strictly
  /// from real persisted check-ins, permitted Video Check-ins, and activities.
  factory AdvancedWellnessAnalysis.compute({
    required List<MoodEntry> moodEntries,
    required List<VideoCheckinRecord> videoCheckins,
    required List<ActivityCompletionRecord> activities,
    DateTime? referenceNow,
  }) {
    final now = referenceNow ?? DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    // 1. Deduplicate and merge real check-ins cleanly
    final eventsById = <String, UnifiedCheckinEvent>{};
    for (final m in moodEntries) {
      final key = m.id.isNotEmpty
          ? 'm_${m.id}'
          : 'm_${m.timestamp.toIso8601String()}_${eventsById.length}';
      eventsById[key] = UnifiedCheckinEvent(
        id: m.id,
        timestamp: m.timestamp,
        mood: m.mood,
        stressLevel: m.stressLevel,
        intensity: m.intensity,
        writtenReflection: m.notes,
        tags: m.emotionTags,
        isVideoCheckin: false,
      );
    }

    for (final v in videoCheckins) {
      if (!v.allowInsightAndMindyUse) continue;
      final hasStructuredData = v.mood != null ||
          v.stressLevel != null ||
          (v.writtenReflection != null && v.writtenReflection!.trim().isNotEmpty) ||
          v.permittedTranscript != null;
      if (!hasStructuredData) continue;
      final key = v.id.isNotEmpty
          ? 'v_${v.id}'
          : 'v_${v.timestamp.toIso8601String()}_${eventsById.length}';
      eventsById[key] = UnifiedCheckinEvent(
        id: v.id,
        timestamp: v.timestamp,
        mood: v.mood,
        stressLevel: v.stressLevel,
        writtenReflection: v.writtenReflection,
        consentedTranscript: v.permittedTranscript,
        tags: v.tags,
        isVideoCheckin: true,
      );
    }

    final timeline = eventsById.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // Deduplicate activity completions safely
    final actsById = <String, ActivityCompletionRecord>{};
    for (final a in activities) {
      final key = a.id.isNotEmpty
          ? a.id
          : '${a.activityId}_${a.completedAt.toIso8601String()}';
      actsById.putIfAbsent(key, () => a);
    }
    final uniqueActivities = actsById.values.toList()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));

    // -------------------------------------------------------------------------
    // DAILY ANALYSIS
    // -------------------------------------------------------------------------
    final todayEvents = timeline
        .where((e) => !e.timestamp.isBefore(todayStart))
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final todayActivities = uniqueActivities
        .where((a) => !a.completedAt.isBefore(todayStart))
        .toList();

    final todayMoodFreq = <String, int>{};
    final todayStresses = <int>[];
    for (final e in todayEvents) {
      if (e.hasSelfReportedMood) {
        final name = e.mood!.trim();
        todayMoodFreq[name] = (todayMoodFreq[name] ?? 0) + 1;
      }
      if (e.stressLevel != null) {
        todayStresses.add(e.stressLevel!);
      }
    }

    String? topDailyMood;
    if (todayMoodFreq.isNotEmpty) {
      final sorted = todayMoodFreq.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      topDailyMood = sorted.first.key;
    }

    final double? avgDailyStress = todayStresses.isNotEmpty
        ? todayStresses.reduce((a, b) => a + b) / todayStresses.length
        : null;

    final intradayChanges = <String>[];
    final moodEventsToday =
        todayEvents.where((e) => e.hasSelfReportedMood).toList();
    for (var i = 0; i < moodEventsToday.length; i++) {
      final ev = moodEventsToday[i];
      final slot = _timeOfDayLabel(ev.timestamp);
      final timeStr = DateFormat('h:mm a').format(ev.timestamp);
      final line =
          '$slot ($timeStr): ${ev.mood}${ev.stressLevel != null ? ' • Stress ${ev.stressLevel}/10' : ''}';
      intradayChanges.add(line);
    }

    final todayActTitles =
        todayActivities.map((a) => a.activityTitle).toList();

    final String dailySummary;
    if (todayEvents.isEmpty && todayActivities.isEmpty) {
      dailySummary =
          'No check-ins or wellness practices recorded today yet. Log a mood or video check-in whenever you want to capture today\'s snapshot.';
    } else {
      final parts = <String>[];
      if (todayEvents.isNotEmpty) {
        parts.add(
          'You recorded ${todayEvents.length} check-in${todayEvents.length == 1 ? '' : 's'} today'
          '${topDailyMood != null ? ' with $topDailyMood reported most often' : ''}',
        );
      }
      if (avgDailyStress != null) {
        parts.add('average stress was ${avgDailyStress.toStringAsFixed(1)}/10');
      }
      if (todayActivities.isNotEmpty) {
        parts.add(
          'completed ${todayActivities.length} wellness activit${todayActivities.length == 1 ? 'y' : 'ies'}',
        );
      }
      dailySummary = '${parts.join('; ')}.';
    }

    final daily = DailyWellnessAnalysis(
      checkInCount: todayEvents.length,
      mostFrequentMood: topDailyMood,
      averageStress: avgDailyStress,
      intradayMoodChanges: intradayChanges,
      completedActivityTitles: todayActTitles,
      summaryText: dailySummary,
    );

    // -------------------------------------------------------------------------
    // WEEKLY ANALYSIS (Past 7 days vs Previous 7 days)
    // -------------------------------------------------------------------------
    final weekStart = todayStart.subtract(const Duration(days: 6));
    final prevWeekStart = weekStart.subtract(const Duration(days: 7));

    final weekEvents =
        timeline.where((e) => !e.timestamp.isBefore(weekStart)).toList();
    final prevWeekEvents = timeline
        .where((e) =>
            !e.timestamp.isBefore(prevWeekStart) &&
            e.timestamp.isBefore(weekStart))
        .toList();

    final weekActivities = uniqueActivities
        .where((a) => !a.completedAt.isBefore(weekStart))
        .toList();
    final prevWeekActivities = uniqueActivities
        .where((a) =>
            !a.completedAt.isBefore(prevWeekStart) &&
            a.completedAt.isBefore(weekStart))
        .toList();

    final weekActiveDaySet = weekEvents.map((e) => _dayKey(e.timestamp)).toSet();
    final weekMoodCounts = <String, int>{};
    final weekStresses = <int>[];
    for (final e in weekEvents) {
      if (e.hasSelfReportedMood) {
        final name = e.mood!.trim();
        weekMoodCounts[name] = (weekMoodCounts[name] ?? 0) + 1;
      }
      if (e.stressLevel != null) weekStresses.add(e.stressLevel!);
    }
    final topWeeklyMoods = (weekMoodCounts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .map((e) => e.key)
        .toList();

    final double? weekAvgStress = weekStresses.isNotEmpty
        ? weekStresses.reduce((a, b) => a + b) / weekStresses.length
        : null;
    final prevWeekStresses = prevWeekEvents
        .where((e) => e.stressLevel != null)
        .map((e) => e.stressLevel!)
        .toList();
    final double? prevWeekAvgStress = prevWeekStresses.isNotEmpty
        ? prevWeekStresses.reduce((a, b) => a + b) / prevWeekStresses.length
        : null;

    final hasEnoughComparison =
        weekEvents.length >= 3 && prevWeekEvents.length >= 3;
    final double? stressDelta = (weekAvgStress != null &&
            prevWeekAvgStress != null &&
            weekStresses.length >= 2 &&
            prevWeekStresses.length >= 2)
        ? weekAvgStress - prevWeekAvgStress
        : null;

    final String weeklyComparisonText;
    if (!hasEnoughComparison) {
      weeklyComparisonText =
          'You have not recorded enough check-ins across both weeks yet for a reliable weekly comparison.';
    } else if (stressDelta != null && stressDelta.abs() >= 0.4) {
      weeklyComparisonText = stressDelta > 0
          ? 'Your reported stress averaged ${stressDelta.toStringAsFixed(1)} points higher than last week (${weekAvgStress!.toStringAsFixed(1)} vs ${prevWeekAvgStress!.toStringAsFixed(1)}).'
          : 'Your reported stress averaged ${stressDelta.abs().toStringAsFixed(1)} points lower than last week (${weekAvgStress!.toStringAsFixed(1)} vs ${prevWeekAvgStress!.toStringAsFixed(1)}).';
    } else {
      weeklyComparisonText =
          'Check-in frequency shifted from ${prevWeekEvents.length} last week to ${weekEvents.length} this week with steady overall balance.';
    }

    final dayFmt = DateFormat('E');
    final dailyTrend = <PeriodTrendPoint>[];
    for (var offset = 0; offset < 7; offset++) {
      final d = weekStart.add(Duration(days: offset));
      final key = _dayKey(d);
      final dayEvs = weekEvents.where((e) => _dayKey(e.timestamp) == key).toList();
      final dayActs =
          weekActivities.where((a) => _dayKey(a.completedAt) == key).toList();
      final st = dayEvs
          .where((e) => e.stressLevel != null)
          .map((e) => e.stressLevel!)
          .toList();
      final val = dayEvs
          .map(_moodValenceScore)
          .whereType<double>()
          .toList();
      dailyTrend.add(
        PeriodTrendPoint(
          label: dayFmt.format(d),
          date: d,
          checkInCount: dayEvs.length,
          activityCount: dayActs.length,
          avgStress: st.isNotEmpty
              ? st.reduce((a, b) => a + b) / st.length
              : null,
          avgMoodScore: val.isNotEmpty
              ? val.reduce((a, b) => a + b) / val.length
              : null,
        ),
      );
    }

    final weeklyRecs = <String>[];
    if (weekEvents.isEmpty) {
      weeklyRecs.add(
        'Log a few quick mood or video check-ins this week to unlock personalized weekly patterns.',
      );
    } else {
      if (weekAvgStress != null && weekAvgStress >= 6.5) {
        weeklyRecs.add(
          'Your reported stress averaged ${weekAvgStress.toStringAsFixed(1)}/10 this week — consider a 3-minute Calm Flow or Focus & Meditation pause.',
        );
      } else if (topWeeklyMoods.isNotEmpty) {
        weeklyRecs.add(
          '${topWeeklyMoods.first} appeared most frequently across your ${weekActiveDaySet.length}/7 active check-in days.',
        );
      }
      if (weekActivities.length > prevWeekActivities.length) {
        weeklyRecs.add(
          'You completed ${weekActivities.length} wellness practices this week (up from ${prevWeekActivities.length} last week).',
        );
      } else if (weekActivities.isEmpty) {
        weeklyRecs.add(
          'Trying Calm Flow or Memory Matrix once or twice this week can add useful context alongside your check-ins.',
        );
      }
    }

    final weekly = WeeklyWellnessAnalysis(
      checkInCount: weekEvents.length,
      previousWeekCheckInCount: prevWeekEvents.length,
      activeDays: weekActiveDaySet.length,
      moodCounts: weekMoodCounts,
      topMoods: topWeeklyMoods,
      averageStress: weekAvgStress,
      stressDeltaVsPreviousWeek: stressDelta,
      completedActivitiesCount: weekActivities.length,
      previousWeekActivitiesCount: prevWeekActivities.length,
      dailyTrend: dailyTrend,
      hasEnoughComparisonData: hasEnoughComparison,
      comparisonSummary: weeklyComparisonText,
      recommendations: weeklyRecs,
    );

    // -------------------------------------------------------------------------
    // MONTHLY ANALYSIS (Past 30 days grouped into 4 weekly windows)
    // -------------------------------------------------------------------------
    final monthStart = todayStart.subtract(const Duration(days: 29));
    final monthEvents =
        timeline.where((e) => !e.timestamp.isBefore(monthStart)).toList();
    final monthActivities = uniqueActivities
        .where((a) => !a.completedAt.isBefore(monthStart))
        .toList();
    final monthActiveDays =
        monthEvents.map((e) => _dayKey(e.timestamp)).toSet().length;
    final monthStresses = monthEvents
        .where((e) => e.stressLevel != null)
        .map((e) => e.stressLevel!)
        .toList();
    final double? monthAvgStress = monthStresses.isNotEmpty
        ? monthStresses.reduce((a, b) => a + b) / monthStresses.length
        : null;

    final segments = <PeriodTrendPoint>[];
    for (var w = 0; w < 4; w++) {
      final segStart = todayStart.subtract(Duration(days: 27 - (w * 7)));
      final segEnd = w == 3
          ? todayStart.add(const Duration(days: 1))
          : segStart.add(const Duration(days: 7));
      final segEvents = monthEvents
          .where((e) =>
              !e.timestamp.isBefore(segStart) && e.timestamp.isBefore(segEnd))
          .toList();
      final segActs = monthActivities
          .where((a) =>
              !a.completedAt.isBefore(segStart) && a.completedAt.isBefore(segEnd))
          .toList();
      final st = segEvents
          .where((e) => e.stressLevel != null)
          .map((e) => e.stressLevel!)
          .toList();
      final val = segEvents
          .map(_moodValenceScore)
          .whereType<double>()
          .toList();
      segments.add(
        PeriodTrendPoint(
          label: 'Wk ${w + 1}',
          date: segStart,
          checkInCount: segEvents.length,
          activityCount: segActs.length,
          avgStress: st.isNotEmpty
              ? st.reduce((a, b) => a + b) / st.length
              : null,
          avgMoodScore: val.isNotEmpty
              ? val.reduce((a, b) => a + b) / val.length
              : null,
        ),
      );
    }

    final scoredWeeks = segments
        .where((s) => s.checkInCount >= 1 && s.avgMoodScore != null)
        .toList();
    String? positivePeriod;
    String? difficultPeriod;
    if (scoredWeeks.length >= 2) {
      scoredWeeks.sort((a, b) => b.avgMoodScore!.compareTo(a.avgMoodScore!));
      final best = scoredWeeks.first;
      final lowest = scoredWeeks.last;
      if ((best.avgMoodScore! - lowest.avgMoodScore!).abs() >= 0.4) {
        positivePeriod =
            '${best.label} (${DateFormat('MMM d').format(best.date)})';
        difficultPeriod =
            '${lowest.label} (${DateFormat('MMM d').format(lowest.date)})';
      }
    }

    final String monthlyProgress;
    if (monthEvents.length < 4 || scoredWeeks.length < 2) {
      monthlyProgress =
          'Record check-ins across multiple weeks to view positive vs difficult periods honestly.';
    } else {
      final firstHalf = scoredWeeks.first;
      final latest = segments.lastWhere(
        (s) => s.checkInCount > 0 && s.avgMoodScore != null,
        orElse: () => scoredWeeks.last,
      );
      final firstSeg = segments.firstWhere(
        (s) => s.checkInCount > 0 && s.avgMoodScore != null,
        orElse: () => firstHalf,
      );
      final delta = latest.avgMoodScore! - firstSeg.avgMoodScore!;
      if (delta >= 0.6) {
        monthlyProgress =
            'Recent check-ins in ${latest.label} rated calmer/brighter than ${firstSeg.label}.';
      } else if (delta <= -0.6) {
        monthlyProgress =
            'Recent check-ins in ${latest.label} reflected heavier mood than ${firstSeg.label}.';
      } else {
        monthlyProgress =
            'Mood balance stayed fairly consistent between ${firstSeg.label} and ${latest.label}.';
      }
    }

    final String monthlySummary = monthEvents.isEmpty
        ? 'No check-ins recorded in the past 30 days yet.'
        : 'Logged ${monthEvents.length} check-in${monthEvents.length == 1 ? '' : 's'} across $monthActiveDays/30 days and completed ${monthActivities.length} wellness activities'
            '${monthAvgStress != null ? ' (avg stress ${monthAvgStress.toStringAsFixed(1)}/10)' : ''}.';

    final monthly = MonthlyWellnessAnalysis(
      checkInCount: monthEvents.length,
      activeDays: monthActiveDays,
      activitiesCount: monthActivities.length,
      averageStress: monthAvgStress,
      weeklySegments: segments,
      positivePeriodLabel: positivePeriod,
      difficultPeriodLabel: difficultPeriod,
      progressSummary: monthlyProgress,
      monthlySummary: monthlySummary,
    );

    // -------------------------------------------------------------------------
    // CAUTIOUS PERSONALIZED INSIGHTS (Non-causal, genuine records only)
    // -------------------------------------------------------------------------
    final insights = <String>[];
    if (weekEvents.length < 3 || prevWeekEvents.length < 3) {
      insights.add(
        'You have not recorded enough check-ins for a reliable weekly comparison.',
      );
    }
    if (stressDelta != null && stressDelta >= 0.5) {
      insights.add(
        'Your reported stress was higher during this week\'s check-ins.',
      );
    } else if (stressDelta != null && stressDelta <= -0.5) {
      insights.add(
        'Your reported stress was lower during this week\'s check-ins compared with last week.',
      );
    }
    if (weekActivities.length > prevWeekActivities.length &&
        weekActivities.isNotEmpty) {
      insights.add('You have completed more wellness activities this week.');
    }

    // Correlation check: breathing/calming days vs non-breathing days (requires >=2 days in each)
    const breathingIds = {
      'calm-flow',
      'focus-meditation',
      'mindful-bubble-pop',
      // Keep historical completion IDs for backward compatibility with past logs.
      'guided-breathing',
      'mindful-meditation',
    };
    final breathingDays = monthActivities
        .where((a) => breathingIds.contains(a.activityId))
        .map((a) => _dayKey(a.completedAt))
        .toSet();
    final evByDay = <String, List<UnifiedCheckinEvent>>{};
    for (final e in monthEvents) {
      evByDay.putIfAbsent(_dayKey(e.timestamp), () => []).add(e);
    }

    final calmOnBreathDays = <double>[];
    final calmOnOtherDays = <double>[];
    for (final entry in evByDay.entries) {
      final vals = entry.value.map(_moodValenceScore).whereType<double>().toList();
      if (vals.isEmpty) continue;
      final dayMean = vals.reduce((a, b) => a + b) / vals.length;
      if (breathingDays.contains(entry.key)) {
        calmOnBreathDays.add(dayMean);
      } else {
        calmOnOtherDays.add(dayMean);
      }
    }
    if (calmOnBreathDays.length >= 2 && calmOnOtherDays.length >= 2) {
      final breathMean =
          calmOnBreathDays.reduce((a, b) => a + b) / calmOnBreathDays.length;
      final otherMean =
          calmOnOtherDays.reduce((a, b) => a + b) / calmOnOtherDays.length;
      if (breathMean - otherMean >= 0.4) {
        insights.add(
          'You reported feeling calmer on days when you completed breathing exercises.',
        );
      }
    }

    if (insights.isEmpty && timeline.isNotEmpty) {
      insights.add(
        'Continue logging check-ins and practices over the coming days so clear personal patterns can emerge.',
      );
    }

    // -------------------------------------------------------------------------
    // SAFE MINDY AI CONTEXT (Permitted self-reports + consented text only)
    // -------------------------------------------------------------------------
    final consentedTexts = <String>[];
    for (final ev in timeline.take(5)) {
      if (ev.consentedTranscript != null &&
          ev.consentedTranscript!.trim().isNotEmpty) {
        consentedTexts.add(ev.consentedTranscript!.trim());
      } else if (ev.writtenReflection != null &&
          ev.writtenReflection!.trim().isNotEmpty) {
        consentedTexts.add(ev.writtenReflection!.trim());
      }
      if (consentedTexts.length >= 3) break;
    }

    String? suggestedActId;
    String? suggestedActTitle;
    if (weekAvgStress != null && weekAvgStress >= 6.0) {
      suggestedActId = 'calm-flow';
      suggestedActTitle = 'Calm Flow';
    } else if (topWeeklyMoods.isNotEmpty &&
        (topWeeklyMoods.first == 'Stressed' ||
            topWeeklyMoods.first == 'Anxious')) {
      suggestedActId = 'focus-meditation';
      suggestedActTitle = 'Focus & Meditation';
    } else if (weekActivities.isEmpty && timeline.isNotEmpty) {
      suggestedActId = 'focus-switch';
      suggestedActTitle = 'Focus Switch';
    }

    final mindyCtx = MindyAnalysisContext(
      dominantMood: topWeeklyMoods.isNotEmpty
          ? topWeeklyMoods.first
          : daily.mostFrequentMood,
      averageStress: weekAvgStress ?? daily.averageStress,
      checkInsLast7Days: weekEvents.length,
      consistencyDaysLast7: weekActiveDaySet.length,
      activitiesLast7Days: weekActivities.length,
      primaryObservation:
          insights.isNotEmpty ? insights.first : weekly.comparisonSummary,
      consentedReflections: consentedTexts,
      suggestedActivityId: suggestedActId,
      suggestedActivityTitle: suggestedActTitle,
    );

    return AdvancedWellnessAnalysis(
      unifiedTimeline: timeline,
      daily: daily,
      weekly: weekly,
      monthly: monthly,
      personalizedInsights: insights,
      mindyContext: mindyCtx,
    );
  }
}
