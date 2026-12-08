import 'activity_models.dart';

class GameRunSummary {
  final DateTime completedAt;
  final int score;
  final int maxScore;
  final int accuracyPercent;
  final int levelReached;
  final int durationSeconds;
  final String difficulty;
  final int xpAwarded;

  const GameRunSummary({
    required this.completedAt,
    required this.score,
    required this.maxScore,
    required this.accuracyPercent,
    required this.levelReached,
    required this.durationSeconds,
    required this.difficulty,
    this.xpAwarded = 0,
  });

  Map<String, dynamic> toMap() => {
        'completedAt': completedAt.toIso8601String(),
        'score': score,
        'maxScore': maxScore,
        'accuracyPercent': accuracyPercent,
        'levelReached': levelReached,
        'durationSeconds': durationSeconds,
        'difficulty': difficulty,
        'xpAwarded': xpAwarded,
      };

  factory GameRunSummary.fromMap(Map<String, dynamic> map) {
    return GameRunSummary(
      completedAt: map['completedAt'] != null
          ? DateTime.tryParse(map['completedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      score: (map['score'] as num?)?.toInt() ?? 0,
      maxScore: (map['maxScore'] as num?)?.toInt() ?? 100,
      accuracyPercent: (map['accuracyPercent'] as num?)?.toInt() ?? 0,
      levelReached: (map['levelReached'] as num?)?.toInt() ?? 1,
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
      difficulty: map['difficulty']?.toString() ?? 'gentle',
      xpAwarded: (map['xpAwarded'] as num?)?.toInt() ?? 0,
    );
  }
}

class GameProgressRecord {
  final String gameId;
  final String userId;
  final int personalBestScore;
  final int highestLevelUnlocked;
  final int? bestTimeSeconds;
  final int bestAccuracyPercent;
  final int totalSessionsCompleted;
  final DateTime? lastPlayedAt;
  final List<GameRunSummary> recentRuns;

  const GameProgressRecord({
    required this.gameId,
    required this.userId,
    this.personalBestScore = 0,
    this.highestLevelUnlocked = 1,
    this.bestTimeSeconds,
    this.bestAccuracyPercent = 0,
    this.totalSessionsCompleted = 0,
    this.lastPlayedAt,
    this.recentRuns = const [],
  });

  GameProgressRecord recordRun({
    required GameResultMetrics metrics,
    required int durationSeconds,
    required int xpAwarded,
    int? unlockedLevelOverride,
  }) {
    final acc = metrics.accuracyPercent;
    final bestScore =
        metrics.score > personalBestScore ? metrics.score : personalBestScore;
    final candidateUnlock = unlockedLevelOverride ?? metrics.levelReached;
    final bestLevel = candidateUnlock > highestLevelUnlocked
        ? candidateUnlock
        : highestLevelUnlocked;
    final bestAcc = acc > bestAccuracyPercent ? acc : bestAccuracyPercent;
    final int? nextBestTime;
    if (durationSeconds <= 0) {
      nextBestTime = bestTimeSeconds;
    } else if (bestTimeSeconds == null || durationSeconds < bestTimeSeconds!) {
      nextBestTime = durationSeconds;
    } else {
      nextBestTime = bestTimeSeconds;
    }

    final newRun = GameRunSummary(
      completedAt: DateTime.now(),
      score: metrics.score,
      maxScore: metrics.maxScore,
      accuracyPercent: acc,
      levelReached: metrics.levelReached,
      durationSeconds: durationSeconds,
      difficulty: metrics.difficulty.name,
      xpAwarded: xpAwarded,
    );

    return GameProgressRecord(
      gameId: gameId,
      userId: userId,
      personalBestScore: bestScore,
      highestLevelUnlocked: bestLevel,
      bestTimeSeconds: nextBestTime,
      bestAccuracyPercent: bestAcc,
      totalSessionsCompleted: totalSessionsCompleted + 1,
      lastPlayedAt: newRun.completedAt,
      recentRuns: [newRun, ...recentRuns.take(11)],
    );
  }

  Map<String, dynamic> toMap() => {
        'gameId': gameId,
        'userId': userId,
        'personalBestScore': personalBestScore,
        'highestLevelUnlocked': highestLevelUnlocked,
        if (bestTimeSeconds != null) 'bestTimeSeconds': bestTimeSeconds,
        'bestAccuracyPercent': bestAccuracyPercent,
        'totalSessionsCompleted': totalSessionsCompleted,
        if (lastPlayedAt != null)
          'lastPlayedAt': lastPlayedAt!.toIso8601String(),
        'recentRuns': recentRuns.map((r) => r.toMap()).toList(),
      };

  factory GameProgressRecord.fromMap(Map<String, dynamic> map) {
    final rawRuns = map['recentRuns'] as List<dynamic>? ?? const [];
    return GameProgressRecord(
      gameId: map['gameId']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      personalBestScore: (map['personalBestScore'] as num?)?.toInt() ?? 0,
      highestLevelUnlocked:
          (map['highestLevelUnlocked'] as num?)?.toInt() ?? 1,
      bestTimeSeconds: (map['bestTimeSeconds'] as num?)?.toInt(),
      bestAccuracyPercent:
          (map['bestAccuracyPercent'] as num?)?.toInt() ?? 0,
      totalSessionsCompleted:
          (map['totalSessionsCompleted'] as num?)?.toInt() ?? 0,
      lastPlayedAt: map['lastPlayedAt'] != null
          ? DateTime.tryParse(map['lastPlayedAt'].toString())
          : null,
      recentRuns: rawRuns
          .whereType<Map>()
          .map((m) => GameRunSummary.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
    );
  }
}
