import 'package:flutter/material.dart';
import '../../digital_twin/domain/digital_twin_model.dart';
import '../../mood_tracking/domain/mood_entry_model.dart';

/// Visual wellbeing states reflected by flowers in the 3D Digital Garden.
enum GardenWellbeingState {
  flourishing,
  balanced,
  wilting,
  severelyWilted,
}

/// Emotional polarity of a single mood check-in for garden adaptation.
enum MoodPolarity {
  positive,
  negative,
  neutral,
}

/// Complete, UI-ready snapshot of the Digital Garden's wellbeing state.
class GardenWellbeingSnapshot {
  final GardenWellbeingState state;
  final double score; // 0..100
  final double vitality; // 0.0 (severely wilted) .. 1.0 (flourishing)
  final int positiveCount;
  final int negativeCount;
  final int neutralCount;
  final int analyzedCount;

  const GardenWellbeingSnapshot({
    required this.state,
    required this.score,
    required this.vitality,
    this.positiveCount = 0,
    this.negativeCount = 0,
    this.neutralCount = 0,
    this.analyzedCount = 0,
  });

  String get label => switch (state) {
        GardenWellbeingState.flourishing => 'Flourishing',
        GardenWellbeingState.balanced => 'Balanced',
        GardenWellbeingState.wilting => 'Wilting',
        GardenWellbeingState.severelyWilted => 'Severely Wilted',
      };

  String get supportiveMessage => switch (state) {
        GardenWellbeingState.flourishing =>
          'Your garden is blooming beautifully.',
        GardenWellbeingState.balanced => 'Your garden is growing steadily.',
        GardenWellbeingState.wilting =>
          'Your garden needs a little care. Take a moment for yourself.',
        GardenWellbeingState.severelyWilted =>
          "It's okay to slow down. Small steps matter.",
      };

  String get subtitle =>
      'Flowers gently reflect recent wellbeing patterns — a visual companion, not a diagnosis.';

  Color get accentColor => switch (state) {
        GardenWellbeingState.flourishing => const Color(0xFF10B981),
        GardenWellbeingState.balanced => const Color(0xFF38BDF8),
        GardenWellbeingState.wilting => const Color(0xFFF59E0B),
        GardenWellbeingState.severelyWilted => const Color(0xFF8B5CF6),
      };

  IconData get icon => switch (state) {
        GardenWellbeingState.flourishing => Icons.local_florist_rounded,
        GardenWellbeingState.balanced => Icons.eco_rounded,
        GardenWellbeingState.wilting => Icons.spa_rounded,
        GardenWellbeingState.severelyWilted => Icons.wb_twilight_rounded,
      };
}

/// Computes the Digital Garden's wellbeing state and continuous 0.0–1.0 flower
/// vitality automatically from the user's **5 most recent saved mood check-ins**.
///
/// Distribution rules:
/// - Missing check-in data keeps a gentle healthy default ([GardenWellbeingState.flourishing]).
/// - Neutral check-ins are classified separately and never counted as negative.
/// - 4–5 negative check-ins -> [GardenWellbeingState.severelyWilted].
/// - 3 negative check-ins -> [GardenWellbeingState.wilting].
/// - Mixed / 1–2 negative / all-neutral -> [GardenWellbeingState.balanced].
/// - Positive pattern with 0 negative check-ins -> [GardenWellbeingState.flourishing].
class GardenWellbeingCalculator {
  static const Set<String> _positiveMoodLabels = {
    'happy',
    'happiness',
    'joy',
    'joyful',
    'calm',
    'calmness',
    'peace',
    'peaceful',
    'excited',
    'excitement',
    'grateful',
    'gratitude',
    'content',
    'energetic',
    'optimistic',
    'relaxed',
    'hopeful',
    'good',
    'great',
  };

  static const Set<String> _negativeMoodLabels = {
    'sad',
    'sadness',
    'stressed',
    'stress',
    'anxious',
    'anxiety',
    'fear',
    'fearful',
    'scared',
    'overwhelmed',
    'distressed',
    'distress',
    'angry',
    'frustrated',
    'lonely',
    'tired',
    'exhausted',
    'low',
    'worried',
  };

  static const Set<String> _neutralMoodLabels = {
    'neutral',
    'focused',
    'okay',
    'fine',
    'steady',
  };

  static MoodPolarity classifyMoodEntry(MoodEntry entry) {
    final moodLower = entry.mood.trim().toLowerCase();
    if (_neutralMoodLabels.contains(moodLower)) {
      return MoodPolarity.neutral;
    }
    if (_negativeMoodLabels.contains(moodLower)) {
      return MoodPolarity.negative;
    }
    if (_positiveMoodLabels.contains(moodLower)) {
      return MoodPolarity.positive;
    }

    // Inspect existing tags or notes if mood label is custom/unrecognized.
    final combinedText = [
      ...entry.emotionTags.map((t) => t.toLowerCase()),
      if (entry.notes != null) entry.notes!.toLowerCase(),
    ].join(' ');

    for (final neg in _negativeMoodLabels) {
      if (combinedText.contains(neg)) return MoodPolarity.negative;
    }
    for (final pos in _positiveMoodLabels) {
      if (combinedText.contains(pos)) return MoodPolarity.positive;
    }

    final stress = entry.stressLevel;
    if ((stress != null && stress >= 7) || entry.intensity <= 3) {
      return MoodPolarity.negative;
    }
    if ((stress == null || stress <= 3) && entry.intensity >= 7) {
      return MoodPolarity.positive;
    }
    return MoodPolarity.neutral;
  }

  static GardenWellbeingState stateForScore(double score) {
    if (score >= 75.0) return GardenWellbeingState.flourishing;
    if (score >= 50.0) return GardenWellbeingState.balanced;
    if (score >= 25.0) return GardenWellbeingState.wilting;
    return GardenWellbeingState.severelyWilted;
  }

  /// Maps a 0–100 score onto continuous 0.0–1.0 vitality with strong visual
  /// separation across all four garden states.
  static double vitalityForScore(double score) {
    final s = score.clamp(0.0, 100.0);
    if (s >= 75.0) {
      return 0.86 + ((s - 75.0) / 25.0) * 0.14;
    }
    if (s >= 50.0) {
      return 0.56 + ((s - 50.0) / 25.0) * 0.24;
    }
    if (s >= 25.0) {
      return 0.24 + ((s - 25.0) / 25.0) * 0.24;
    }
    return (s / 25.0) * 0.16;
  }

  static double defaultScoreForState(GardenWellbeingState state) => switch (state) {
        GardenWellbeingState.flourishing => 92.0,
        GardenWellbeingState.balanced => 60.0,
        GardenWellbeingState.wilting => 38.0,
        GardenWellbeingState.severelyWilted => 10.0,
      };

  static GardenWellbeingSnapshot fromScore(
    double score, {
    int positiveCount = 0,
    int negativeCount = 0,
    int neutralCount = 0,
    int analyzedCount = 0,
  }) {
    final clamped = score.clamp(0.0, 100.0);
    return GardenWellbeingSnapshot(
      state: stateForScore(clamped),
      score: clamped,
      vitality: vitalityForScore(clamped),
      positiveCount: positiveCount,
      negativeCount: negativeCount,
      neutralCount: neutralCount,
      analyzedCount: analyzedCount,
    );
  }

  static GardenWellbeingSnapshot calculate({
    required List<MoodEntry> moods,
    DigitalTwinModel? twin,
    int activityCount = 0,
    double? previousSmoothedScore,
  }) {
    // Missing check-in data keeps a gentle healthy default garden appearance.
    if (moods.isEmpty) {
      return fromScore(84.0);
    }

    final sorted = List<MoodEntry>.from(moods)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final recent = sorted.take(5).toList();

    int positiveCount = 0;
    int negativeCount = 0;
    int neutralCount = 0;

    for (final entry in recent) {
      switch (classifyMoodEntry(entry)) {
        case MoodPolarity.positive:
          positiveCount++;
        case MoodPolarity.negative:
          negativeCount++;
        case MoodPolarity.neutral:
          neutralCount++;
      }
    }

    final double score;
    if (negativeCount >= 4) {
      score = negativeCount >= 5 ? 6.0 : 14.0;
    } else if (negativeCount == 3) {
      score = 36.0;
    } else if (negativeCount == 0) {
      score = positiveCount > 0
          ? (positiveCount == recent.length ? 94.0 : 82.0)
          : 64.0; // Pure neutral pattern stays balanced.
    } else {
      // 1 or 2 negative check-ins (e.g. 3 positive + 2 negative, or mixed).
      score = negativeCount == 2 ? 56.0 : 66.0;
    }

    return fromScore(
      score,
      positiveCount: positiveCount,
      negativeCount: negativeCount,
      neutralCount: neutralCount,
      analyzedCount: recent.length,
    );
  }
}
