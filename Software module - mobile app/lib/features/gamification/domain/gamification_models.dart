import 'dart:math';

enum CharacterAppearancePreference { female, male, neutral }

class UserLevelInfo {
  final int level;
  final String title;
  final int currentXP;
  final int minXP;
  final int maxXP;
  final int progressPercent;
  final int xpToNextLevel;

  const UserLevelInfo({
    required this.level,
    required this.title,
    required this.currentXP,
    required this.minXP,
    required this.maxXP,
    required this.progressPercent,
    required this.xpToNextLevel,
  });
}

class AchievementBadge {
  final String id;
  final String name;
  final String description;
  final String category; // 'checkin', 'streak', 'activity', 'evolution'
  final String icon;
  final String colorHex;
  final int currentProgress;
  final int target;
  final bool isUnlocked;
  final int xpReward;

  const AchievementBadge({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.icon,
    required this.colorHex,
    required this.currentProgress,
    required this.target,
    required this.isUnlocked,
    required this.xpReward,
  });
}

class DailyQuest {
  final String id;
  final String title;
  final String description;
  final int xpReward;
  final String icon;
  final bool isCompleted;
  final String category; // 'checkin', 'activity', 'reflection'

  const DailyQuest({
    required this.id,
    required this.title,
    required this.description,
    required this.xpReward,
    required this.icon,
    required this.isCompleted,
    required this.category,
  });
}

class DigitalTwinVisualState {
  final int stage; // 1 to 4
  final String stageName;
  final String stageDescription;
  final String auraColorHex;
  final double pulseRateSeconds;
  final String resonanceLabel;
  final String nextStageThresholdText;
  final int stageProgressPercent;

  const DigitalTwinVisualState({
    required this.stage,
    required this.stageName,
    required this.stageDescription,
    required this.auraColorHex,
    required this.pulseRateSeconds,
    required this.resonanceLabel,
    required this.nextStageThresholdText,
    required this.stageProgressPercent,
  });
}

class GamificationState {
  final int totalXP;
  final UserLevelInfo levelInfo;
  final List<AchievementBadge> badges;
  final List<DailyQuest> dailyQuests;
  final DigitalTwinVisualState twinVisual;
  final CharacterAppearancePreference characterPreference;

  const GamificationState({
    required this.totalXP,
    required this.levelInfo,
    required this.badges,
    required this.dailyQuests,
    required this.twinVisual,
    this.characterPreference = CharacterAppearancePreference.neutral,
  });
}

class UserXpSummary {
  final int totalXP;
  final int dailyXP;
  final UserLevelInfo levelInfo;
  final int dailyRewardedActivities;
  final int dailyRewardedCap;

  const UserXpSummary({
    required this.totalXP,
    required this.dailyXP,
    required this.levelInfo,
    required this.dailyRewardedActivities,
    this.dailyRewardedCap = 6,
  });

  int get nextLevelNumber => levelInfo.level < 6 ? levelInfo.level + 1 : 6;
  bool get isMaxLevel => levelInfo.level >= 6 && levelInfo.xpToNextLevel == 0;
}

List<AchievementBadge> computeDynamicBadges({
  required int moodCount,
  required int streak,
  required int activityCount,
  required int gardenWaters,
  required int gardenXP,
}) {
  return [
    AchievementBadge(
      id: 'badge-first-checkin',
      name: 'First Reflection',
      description: 'Recorded your first self-reported mood check-in.',
      category: 'checkin',
      icon: 'edit_note',
      colorHex: '#5C39E0',
      currentProgress: min(1, moodCount),
      target: 1,
      isUnlocked: moodCount >= 1,
      xpReward: 50,
    ),
    AchievementBadge(
      id: 'badge-streak-3',
      name: 'Consistency Spark',
      description: 'Maintain a 3-day reflection streak.',
      category: 'streak',
      icon: 'local_fire_department',
      colorHex: '#D97706',
      currentProgress: min(3, streak),
      target: 3,
      isUnlocked: streak >= 3,
      xpReward: 75,
    ),
    AchievementBadge(
      id: 'badge-first-activity',
      name: 'Mindfulness Explorer',
      description: 'Complete your first wellness practice.',
      category: 'activity',
      icon: 'spa',
      colorHex: '#10B981',
      currentProgress: min(1, activityCount),
      target: 1,
      isUnlocked: activityCount >= 1,
      xpReward: 50,
    ),
    AchievementBadge(
      id: 'badge-activity-5',
      name: 'Steady Practitioner',
      description: 'Complete 5 mindful or calming sessions.',
      category: 'activity',
      icon: 'self_improvement',
      colorHex: '#0EA5E9',
      currentProgress: min(5, activityCount),
      target: 5,
      isUnlocked: activityCount >= 5,
      xpReward: 100,
    ),
    AchievementBadge(
      id: 'badge-garden-care',
      name: 'Sanctuary Keeper',
      description: 'Water plants 3 times or earn 60 Sanctuary XP.',
      category: 'evolution',
      icon: 'yard',
      colorHex: '#059669',
      currentProgress: min(3, gardenWaters),
      target: 3,
      isUnlocked: gardenWaters >= 3 || gardenXP >= 60,
      xpReward: 80,
    ),
    AchievementBadge(
      id: 'badge-twin-stage-3',
      name: 'Twin Harmonizer',
      description: 'Reach 10+ mood check-ins to harmonize your Digital Twin.',
      category: 'evolution',
      icon: 'neurology',
      colorHex: '#8B7CF6',
      currentProgress: min(10, moodCount),
      target: 10,
      isUnlocked: moodCount >= 10,
      xpReward: 150,
    ),
  ];
}

const List<Map<String, dynamic>> levelTiers = [
  {'level': 1, 'title': 'Mindful Explorer', 'minXP': 0, 'maxXP': 150},
  {'level': 2, 'title': 'Self-Aware Seeker', 'minXP': 150, 'maxXP': 400},
  {'level': 3, 'title': 'Grounded Practitioner', 'minXP': 400, 'maxXP': 800},
  {'level': 4, 'title': 'Emotional Alchemist', 'minXP': 800, 'maxXP': 1400},
  {'level': 5, 'title': 'Resilient Navigator', 'minXP': 1400, 'maxXP': 2200},
  {'level': 6, 'title': 'Holistic Sage', 'minXP': 2200, 'maxXP': 3500},
];

UserLevelInfo computeLevelInfo(int totalXP) {
  Map<String, dynamic> currentTier = levelTiers.first;
  for (int i = levelTiers.length - 1; i >= 0; i--) {
    if (totalXP >= (levelTiers[i]['minXP'] as int)) {
      currentTier = levelTiers[i];
      break;
    }
  }

  final minXP = currentTier['minXP'] as int;
  final maxXP = currentTier['maxXP'] as int;
  final range = maxXP - minXP;
  final inTier = max(0, totalXP - minXP);
  final progress = min(100, ((inTier / range) * 100).round());
  final toNext = max(0, maxXP - totalXP);

  return UserLevelInfo(
    level: currentTier['level'] as int,
    title: currentTier['title'] as String,
    currentXP: totalXP,
    minXP: minXP,
    maxXP: maxXP,
    progressPercent: progress,
    xpToNextLevel: toNext,
  );
}

DigitalTwinVisualState computeEvolutionStage(int checkinCount, double? wellbeingScore) {
  if (checkinCount >= 20) {
    return const DigitalTwinVisualState(
      stage: 4,
      stageName: 'Luminous Companion',
      stageDescription: 'Rich historical record establishing robust behavioral baselines.',
      auraColorHex: '#10B981',
      pulseRateSeconds: 4.5,
      resonanceLabel: 'High Behavioral Resonance',
      nextStageThresholdText: 'Maximum Stage Reached',
      stageProgressPercent: 100,
    );
  } else if (checkinCount >= 10) {
    final needed = 20 - checkinCount;
    final progress = min(100, (((checkinCount - 10) / 10) * 100).round());
    return DigitalTwinVisualState(
      stage: 3,
      stageName: 'Harmonized Twin',
      stageDescription: 'Established pattern recognition reflecting your active daily trajectory.',
      auraColorHex: '#8B7CF6',
      pulseRateSeconds: 4.0,
      resonanceLabel: 'Harmonized Pattern Tracking',
      nextStageThresholdText: '$needed check-ins until Stage 4 (Luminous Companion)',
      stageProgressPercent: progress,
    );
  } else if (checkinCount >= 4) {
    final needed = 10 - checkinCount;
    final progress = min(100, (((checkinCount - 4) / 6) * 100).round());
    return DigitalTwinVisualState(
      stage: 2,
      stageName: 'Calibrating Essence',
      stageDescription: 'Preliminary baseline established. Reflecting recurring presence patterns.',
      auraColorHex: '#38BDF8',
      pulseRateSeconds: 3.5,
      resonanceLabel: 'Calibrating Baseline Flow',
      nextStageThresholdText: '$needed check-ins until Stage 3 (Harmonized Twin)',
      stageProgressPercent: progress,
    );
  } else {
    final needed = max(1, 4 - checkinCount);
    final progress = min(100, ((checkinCount / 3) * 100).round());
    return DigitalTwinVisualState(
      stage: 1,
      stageName: 'Seed of Awareness',
      stageDescription: 'Foundational orientation. Your Twin is learning your self-reflection rhythm.',
      auraColorHex: '#C4B5FD',
      pulseRateSeconds: 3.0,
      resonanceLabel: 'Foundational Baseline Learning',
      nextStageThresholdText: '$needed check-ins until Stage 2 (Calibrating Essence)',
      stageProgressPercent: progress,
    );
  }
}

