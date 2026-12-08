import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../mood_tracking/domain/mood_entry_model.dart';

enum MoodAnalyticsRange {
  last7Days,
  last30Days,
  allTime,
}

extension MoodAnalyticsRangeX on MoodAnalyticsRange {
  String get label {
    switch (this) {
      case MoodAnalyticsRange.last7Days:
        return 'Last 7 days';
      case MoodAnalyticsRange.last30Days:
        return 'Last 30 days';
      case MoodAnalyticsRange.allTime:
        return 'All time';
    }
  }
}

class MoodCategoryMeta {
  final String name;
  final String emoji;
  final Color color;
  final Color surfaceTint;

  const MoodCategoryMeta({
    required this.name,
    required this.emoji,
    required this.color,
    required this.surfaceTint,
  });
}

class MoodDistributionStat {
  final MoodCategoryMeta meta;
  final int count;
  final double percentage;

  const MoodDistributionStat({
    required this.meta,
    required this.count,
    required this.percentage,
  });
}

class DailyMoodTimelineDay {
  final DateTime date;
  final List<MoodEntry> entries;

  const DailyMoodTimelineDay({
    required this.date,
    required this.entries,
  });

  bool get hasEntries => entries.isNotEmpty;
}

class StressDataPoint {
  final DateTime timestamp;
  final int stressLevel;
  final String mood;
  final String? notes;

  const StressDataPoint({
    required this.timestamp,
    required this.stressLevel,
    required this.mood,
    this.notes,
  });
}

class MoodAnalyticsSummary {
  final MoodAnalyticsRange range;
  final int totalMoodEntriesCount;
  final List<MoodEntry> filteredEntries;
  final List<MoodDistributionStat> distribution;
  final List<DailyMoodTimelineDay> timelineDays;
  final List<StressDataPoint> stressPoints;
  final double? averageStress;
  final int? highestStress;
  final int? lowestStress;

  const MoodAnalyticsSummary({
    required this.range,
    required this.totalMoodEntriesCount,
    required this.filteredEntries,
    required this.distribution,
    required this.timelineDays,
    required this.stressPoints,
    this.averageStress,
    this.highestStress,
    this.lowestStress,
  });

  bool get hasAnyRecordedMoods => totalMoodEntriesCount > 0;
  bool get hasFilteredMoods => filteredEntries.isNotEmpty;

  static const List<MoodCategoryMeta> supportedMoods = [
    MoodCategoryMeta(
      name: 'Happy',
      emoji: '😊',
      color: Color(0xFFF59E0B),
      surfaceTint: Color(0xFFFEF3C7),
    ),
    MoodCategoryMeta(
      name: 'Calm',
      emoji: '😌',
      color: Color(0xFF10B981),
      surfaceTint: Color(0xFFD1FAE5),
    ),
    MoodCategoryMeta(
      name: 'Neutral',
      emoji: '😐',
      color: Color(0xFF64748B),
      surfaceTint: Color(0xFFF1F5F9),
    ),
    MoodCategoryMeta(
      name: 'Stressed',
      emoji: '😣',
      color: Color(0xFFF97316),
      surfaceTint: Color(0xFFFFEDD5),
    ),
    MoodCategoryMeta(
      name: 'Sad',
      emoji: '😔',
      color: Color(0xFF6366F1),
      surfaceTint: Color(0xFFE0E7FF),
    ),
    MoodCategoryMeta(
      name: 'Anxious',
      emoji: '😰',
      color: Color(0xFFEC4899),
      surfaceTint: Color(0xFFFCE7F3),
    ),
  ];

  static MoodCategoryMeta metaForMood(String rawMood) {
    final normalized = rawMood.trim().toLowerCase();
    for (final m in supportedMoods) {
      if (m.name.toLowerCase() == normalized) return m;
    }
    return const MoodCategoryMeta(
      name: 'Other',
      emoji: '🌿',
      color: AppColors.primary,
      surfaceTint: AppColors.secondaryLight,
    );
  }

  factory MoodAnalyticsSummary.fromEntries(
    List<MoodEntry> entries, {
    required MoodAnalyticsRange range,
    DateTime? referenceNow,
  }) {
    final now = referenceNow ?? DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    // Deduplicate entries by id cleanly while preserving latest order.
    final byId = <String, MoodEntry>{};
    for (final entry in entries) {
      if (entry.id.isEmpty) {
        byId['${entry.timestamp.toIso8601String()}_${entry.mood}_${byId.length}'] =
            entry;
      } else {
        byId.putIfAbsent(entry.id, () => entry);
      }
    }
    final uniqueEntries = byId.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    DateTime? cutoff;
    if (range == MoodAnalyticsRange.last7Days) {
      cutoff = todayStart.subtract(const Duration(days: 6));
    } else if (range == MoodAnalyticsRange.last30Days) {
      cutoff = todayStart.subtract(const Duration(days: 29));
    }

    final filtered = cutoff == null
        ? List<MoodEntry>.from(uniqueEntries)
        : uniqueEntries
            .where((e) => !e.timestamp.isBefore(cutoff!))
            .toList();

    // 1. Mood distribution counts & exact percentages
    final counts = <String, int>{};
    final displayMetaByKey = <String, MoodCategoryMeta>{
      for (final m in supportedMoods) m.name.toLowerCase(): m,
    };

    for (final e in filtered) {
      final key = e.mood.trim().toLowerCase();
      displayMetaByKey.putIfAbsent(key, () => metaForMood(e.mood));
      counts[key] = (counts[key] ?? 0) + 1;
    }

    final total = filtered.length;
    final distribution = <MoodDistributionStat>[];
    for (final key in displayMetaByKey.keys) {
      final count = counts[key] ?? 0;
      final pct = total > 0 ? (count / total) * 100.0 : 0.0;
      distribution.add(
        MoodDistributionStat(
          meta: displayMetaByKey[key]!,
          count: count,
          percentage: pct,
        ),
      );
    }

    // 2. Categorical daily timeline (does not fabricate missing days)
    final ascending = List<MoodEntry>.from(filtered)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final entriesByDay = <DateTime, List<MoodEntry>>{};
    for (final e in ascending) {
      final dayKey =
          DateTime(e.timestamp.year, e.timestamp.month, e.timestamp.day);
      entriesByDay.putIfAbsent(dayKey, () => []).add(e);
    }

    final timelineDays = <DailyMoodTimelineDay>[];
    if (filtered.isNotEmpty) {
      late final DateTime spanStart;
      late final DateTime spanEnd;
      if (range == MoodAnalyticsRange.last7Days) {
        spanStart = todayStart.subtract(const Duration(days: 6));
        spanEnd = todayStart;
      } else if (range == MoodAnalyticsRange.last30Days) {
        spanStart = todayStart.subtract(const Duration(days: 29));
        spanEnd = todayStart;
      } else {
        final first = ascending.first.timestamp;
        final last = ascending.last.timestamp;
        spanStart = DateTime(first.year, first.month, first.day);
        spanEnd = DateTime(last.year, last.month, last.day);
      }

      final dayCount = spanEnd.difference(spanStart).inDays;

      // For very long All Time spans (> 60 days), keep recorded days cleanly;
      // for 7d / 30d or <= 60d spans, plot the exact calendar range so gaps
      // without check-ins remain visibly unrecorded without fabricated records.
      if (dayCount <= 60) {
        for (int i = 0; i <= dayCount; i++) {
          final d = DateTime(
            spanStart.year,
            spanStart.month,
            spanStart.day + i,
          );
          timelineDays.add(
            DailyMoodTimelineDay(
              date: d,
              entries: entriesByDay[d] ?? const [],
            ),
          );
        }
      } else {
        final sortedDays = entriesByDay.keys.toList()..sort();
        for (final d in sortedDays) {
          timelineDays.add(
            DailyMoodTimelineDay(
              date: d,
              entries: entriesByDay[d]!,
            ),
          );
        }
      }
    }

    // 3. Dedicated Stress Trend (actual 1-10 values only)
    final stressPoints = <StressDataPoint>[];
    for (final e in ascending) {
      if (e.stressLevel != null) {
        stressPoints.add(
          StressDataPoint(
            timestamp: e.timestamp,
            stressLevel: e.stressLevel!.clamp(1, 10),
            mood: e.mood,
            notes: e.notes,
          ),
        );
      }
    }

    double? avgStress;
    int? maxStress;
    int? minStress;
    if (stressPoints.isNotEmpty) {
      int sum = 0;
      int hi = stressPoints.first.stressLevel;
      int lo = stressPoints.first.stressLevel;
      for (final p in stressPoints) {
        sum += p.stressLevel;
        if (p.stressLevel > hi) hi = p.stressLevel;
        if (p.stressLevel < lo) lo = p.stressLevel;
      }
      avgStress = sum / stressPoints.length;
      maxStress = hi;
      minStress = lo;
    }

    return MoodAnalyticsSummary(
      range: range,
      totalMoodEntriesCount: uniqueEntries.length,
      filteredEntries: filtered,
      distribution: distribution,
      timelineDays: timelineDays,
      stressPoints: stressPoints,
      averageStress: avgStress,
      highestStress: maxStress,
      lowestStress: minStress,
    );
  }
}
