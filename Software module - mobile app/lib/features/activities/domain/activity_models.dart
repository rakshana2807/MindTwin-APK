enum GameDifficulty {
  gentle,
  balanced,
  deepFocus;

  String get label {
    switch (this) {
      case GameDifficulty.gentle:
        return 'Gentle';
      case GameDifficulty.balanced:
        return 'Balanced';
      case GameDifficulty.deepFocus:
        return 'Deep Focus';
    }
  }
}

class GameResultMetrics {
  final int score;
  final int maxScore;
  final GameDifficulty difficulty;
  final int levelReached;
  final String highlightLabel;

  const GameResultMetrics({
    required this.score,
    this.maxScore = 100,
    this.difficulty = GameDifficulty.gentle,
    this.levelReached = 1,
    this.highlightLabel = 'Calm Focus',
  });

  int get accuracyPercent =>
      maxScore > 0 ? ((score / maxScore) * 100).round().clamp(0, 100) : 100;

  Map<String, dynamic> toSnapshot() => {
        'score': score,
        'maxScore': maxScore,
        'difficulty': difficulty.name,
        'levelReached': levelReached,
        'highlightLabel': highlightLabel,
      };
}

class ActivityGameStats {
  final int sessionsPlayed;
  final int bestScore;
  final String highestDifficulty;

  const ActivityGameStats({
    required this.sessionsPlayed,
    required this.bestScore,
    required this.highestDifficulty,
  });

  static ActivityGameStats fromRecords(
    String activityId,
    List<ActivityCompletionRecord> history,
  ) {
    final matches =
        history.where((r) => r.activityId == activityId).toList();
    if (matches.isEmpty) {
      return const ActivityGameStats(
        sessionsPlayed: 0,
        bestScore: 0,
        highestDifficulty: 'Gentle',
      );
    }

    int best = 0;
    int tierRank = 0;
    String diffLabel = 'Gentle';

    for (final rec in matches) {
      final snap = rec.contextSnapshot;
      if (snap != null) {
        final score = (snap['score'] as num?)?.toInt() ?? 0;
        if (score > best) best = score;
        final diff = snap['difficulty']?.toString() ?? 'gentle';
        final rank = diff == 'deepFocus'
            ? 3
            : diff == 'balanced'
                ? 2
                : 1;
        if (rank > tierRank) {
          tierRank = rank;
          diffLabel = diff == 'deepFocus'
              ? 'Deep Focus'
              : diff == 'balanced'
                  ? 'Balanced'
                  : 'Gentle';
        }
      }
    }

    return ActivityGameStats(
      sessionsPlayed: matches.length,
      bestScore: best,
      highestDifficulty: diffLabel,
    );
  }
}

class HealthyRewardPolicy {
  static const int baseSessionXP = 50;
  static const int dailyRewardedSessionCap = 6;

  static int countTodaySessions(List<ActivityCompletionRecord> history) {
    final now = DateTime.now();
    return history.where((r) {
      return r.completedAt.year == now.year &&
          r.completedAt.month == now.month &&
          r.completedAt.day == now.day;
    }).length;
  }

  static bool isDailyCapReached(List<ActivityCompletionRecord> history) =>
      countTodaySessions(history) >= dailyRewardedSessionCap;

  static int xpForNewCompletion(List<ActivityCompletionRecord> history) =>
      isDailyCapReached(history) ? 0 : baseSessionXP;
}

class ActivityItem {
  final String id;
  final String title;
  final String description;
  final String icon;
  final String colorClass; // 'purple', 'green', 'violet', 'neutral', 'orange'
  final String category; // 'calming', 'grounding', 'reflection', 'focus', 'rest', 'creative', 'games'
  final int durationMinutes;
  final String details;
  final String guidancePrompt;
  final String benefitsSummary;

  const ActivityItem({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.colorClass,
    required this.category,
    required this.durationMinutes,
    required this.details,
    required this.guidancePrompt,
    required this.benefitsSummary,
  });

  bool get isInteractiveModule => const {
        'memory-matrix',
        'pattern-architect',
        'focus-switch',
        'logic-escape',
        'calm-flow',
        'mindful-bubble-pop',
        'memory-match',
        'pattern-puzzle',
        'cloud-drawing',
        'emotion-recognition',
        'gentle-focus',
      }.contains(id);

  String get practiceTypeLabel =>
      isInteractiveModule ? 'Mini-Game' : 'Guided Practice';
}

class ActivityCompletionRecord {
  final String id;
  final String activityId;
  final String activityTitle;
  final DateTime completedAt;
  final int durationSeconds;
  final String? userFeedback; // 'helpful', 'neutral', 'not_helpful'
  final String feedbackNote;
  final bool wasCompleted;
  final Map<String, dynamic>? contextSnapshot;

  const ActivityCompletionRecord({
    required this.id,
    required this.activityId,
    required this.activityTitle,
    required this.completedAt,
    required this.durationSeconds,
    this.userFeedback,
    this.feedbackNote = '',
    this.wasCompleted = true,
    this.contextSnapshot,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'activityId': activityId,
      'activityTitle': activityTitle,
      'completedAt': completedAt.toIso8601String(),
      'durationSeconds': durationSeconds,
      'userFeedback': userFeedback,
      'feedbackNote': feedbackNote,
      'wasCompleted': wasCompleted,
      'contextSnapshot': contextSnapshot,
    };
  }

  factory ActivityCompletionRecord.fromMap(Map<String, dynamic> map) {
    return ActivityCompletionRecord(
      id: map['id']?.toString() ?? 'comp-${DateTime.now().millisecondsSinceEpoch}',
      activityId: map['activityId']?.toString() ?? 'calm-flow',
      activityTitle: map['activityTitle']?.toString() ?? 'Calm Flow',
      completedAt: map['completedAt'] != null
          ? DateTime.tryParse(map['completedAt']) ?? DateTime.now()
          : DateTime.now(),
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 180,
      userFeedback: map['userFeedback']?.toString(),
      feedbackNote: map['feedbackNote']?.toString() ?? '',
      wasCompleted: map['wasCompleted'] ?? true,
      contextSnapshot: map['contextSnapshot'] != null
          ? Map<String, dynamic>.from(map['contextSnapshot'] as Map)
          : null,
    );
  }
}

const List<ActivityItem> activityCatalog = [
  ActivityItem(
    id: 'memory-matrix',
    title: 'Memory Matrix',
    description: 'Spatial tile sequence recall',
    icon: 'grid_on',
    colorClass: 'purple',
    category: 'games',
    durationMinutes: 4,
    details:
        'Observe an illuminated sequence across the matrix grid, then calmly reproduce it in exact order as patterns grow across 5 levels.',
    guidancePrompt:
        'Take in the spatial path visually without rushing, then recall each tile step by step.',
    benefitsSummary:
        'Exercises working visual memory, recall accuracy, and steady attention.',
  ),
  ActivityItem(
    id: 'pattern-architect',
    title: 'Pattern Architect',
    description: 'Visual matrix rule deduction',
    icon: 'view_quilt',
    colorClass: 'violet',
    category: 'games',
    durationMinutes: 4,
    details:
        'Examine 3x3 visual grids of shapes, hues, and rhythms to deduce which piece completes the missing cell.',
    guidancePrompt:
        'Compare rows left-to-right and columns top-to-bottom to spot how shapes and counts evolve.',
    benefitsSummary:
        'Strengthens structured visual reasoning and calm problem solving.',
  ),
  ActivityItem(
    id: 'focus-switch',
    title: 'Focus Switch',
    description: 'Mindful rule-shifting attention',
    icon: 'swap_horiz',
    colorClass: 'green',
    category: 'games',
    durationMinutes: 3,
    details:
        'Follow changing target rules across calm rounds, shifting cleanly between matching shapes and colors amid gentle distractors.',
    guidancePrompt:
        'Check the instruction bar carefully before each tap as the matching rule shifts.',
    benefitsSummary:
        'Trains cognitive flexibility and deliberate impulse control without countdown panic.',
  ),
  ActivityItem(
    id: 'logic-escape',
    title: 'Logic Escape',
    description: 'Progressive deductive chambers',
    icon: 'lock_open',
    colorClass: 'orange',
    category: 'games',
    durationMinutes: 5,
    details:
        'Solve 4 sequential chambers combining number patterns, visual symbol scales, spatial directions, and deductive locks.',
    guidancePrompt:
        'Unlock each chamber one step at a time using hints whenever helpful.',
    benefitsSummary:
        'Encourages sequential reasoning and rewarding puzzle progression.',
  ),
  ActivityItem(
    id: 'calm-flow',
    title: 'Calm Flow',
    description: 'Paced breath & ambient sanctuary',
    icon: 'waves',
    colorClass: 'green',
    category: 'calming',
    durationMinutes: 3,
    details:
        'An adult visual breathing sanctuary featuring adjustable session durations, soothing breath cadences, and optional ambient soundscapes.',
    guidancePrompt:
        'Choose a comfortable duration and optional soft sound, then breathe along at your natural pace.',
    benefitsSummary:
        'Supports autonomic slowing and relaxed decompression without grading or pressure.',
  ),
  ActivityItem(
    id: 'mindful-bubble-pop',
    title: 'Mindful Bubble Pop',
    description: 'Soothing floating bubbles',
    icon: 'bubble_chart',
    colorClass: 'green',
    category: 'games',
    durationMinutes: 3,
    details:
        'Tap or click softly floating bubbles to pop them with gentle water-drop ripples and calming chimes. No countdown stress.',
    guidancePrompt:
        'Gently pop floating bubbles as they drift upwards. Release each one in quiet presence.',
    benefitsSummary: 'Provides satisfying sensory decompression and tactile focus.',
  ),
  ActivityItem(
    id: 'memory-match',
    title: 'Memory Match',
    description: 'Calm wellness card pairs',
    icon: 'grid_view',
    colorClass: 'green',
    category: 'games',
    durationMinutes: 3,
    details:
        'A soothing memory mini-game. Flip cards and match identical wellness symbols at your own relaxed pace.',
    guidancePrompt:
        'Notice each symbol as you flip. Focus gently on finding pairs without rush or stress.',
    benefitsSummary: 'Sharpens short-term memory and mindful concentration.',
  ),
  ActivityItem(
    id: 'pattern-puzzle',
    title: 'Pattern Puzzle',
    description: 'Harmonic visual sequences',
    icon: 'extension',
    colorClass: 'purple',
    category: 'games',
    durationMinutes: 3,
    details:
        'Discover the next item in beautiful celestial, botanical, and rhythmic sequences with gentle explanatory feedback.',
    guidancePrompt:
        'Observe the natural rhythm of the sequence and select what harmoniously completes it.',
    benefitsSummary: 'Engages gentle logical reasoning and pattern awareness.',
  ),
  ActivityItem(
    id: 'cloud-drawing',
    title: 'Cloud Drawing',
    description: 'Interactive creative studio & emojis',
    icon: 'cloud',
    colorClass: 'violet',
    category: 'creative',
    durationMinutes: 5,
    details:
        'Express yourself on an interactive studio canvas featuring pastel colors, distinct brush styles, cloud shapes, movable & resizable emojis, undo/redo, eraser, and saved artworks.',
    guidancePrompt:
        'Sketch freely with brushes, clouds, and emojis. Save your drawings and revisit them anytime.',
    benefitsSummary: 'Encourages creative flow, playful expression, and sensory calm.',
  ),
  ActivityItem(
    id: 'emotion-recognition',
    title: 'Emotion Recognition',
    description: 'Empathy & expression game',
    icon: 'theater_comedy',
    colorClass: 'violet',
    category: 'games',
    durationMinutes: 4,
    details:
        'Identify emotions expressed by fictional illustrated characters and discover compassionate social-emotional insights.',
    guidancePrompt:
        'Look at the character\'s facial expression clues and discover what emotion they are conveying.',
    benefitsSummary: 'Deepens emotional literacy and empathetic perspective-taking.',
  ),
  ActivityItem(
    id: 'gentle-focus',
    title: 'Gentle Focus Game',
    description: 'Progressive pattern & focus challenge',
    icon: 'center_focus_strong',
    colorClass: 'orange',
    category: 'games',
    durationMinutes: 4,
    details:
        'A progressive visual focus challenge with increasing grid complexity, distractor shapes, ordered sequence rounds, accuracy tracking, and unlockable levels.',
    guidancePrompt:
        'Track target symbols accurately amid distractors across progressive rounds at a fair, steady pace.',
    benefitsSummary: 'Builds sustained visual attention, impulse filtering, and accuracy.',
  ),
  ActivityItem(
    id: 'focus-meditation',
    title: 'Focus & Meditation',
    description: 'Guided mindfulness & attention reset',
    icon: 'self_improvement',
    colorClass: 'green',
    category: 'focus',
    durationMinutes: 5,
    details:
        'Combined Meditation & Focus Reset workspace with guided breathing, body relaxation, mindfulness timers, optional ambient audio, distraction-reduction tips, and concentration preparation routines.',
    guidancePrompt:
        'Switch between calm Meditation sessions and structured Focus Reset exercises tailored to your duration.',
    benefitsSummary: 'Supports steady presence, physical unwinding, and clear return to study or work.',
  ),
  ActivityItem(
    id: 'reflective-journaling',
    title: 'Reflective Journaling',
    description: 'Distraction-free private writing space',
    icon: 'edit_note',
    colorClass: 'violet',
    category: 'reflection',
    durationMinutes: 5,
    details:
        'Write titled private entries with thoughtful emotional prompts, date stamps, and full history saved securely under your personal account.',
    guidancePrompt:
        'Choose a reflection prompt or write openly at your own pace. Revisit, edit, or organize entries under Your Journals.',
    benefitsSummary: 'Supports emotional clarity, self-understanding, and structured reflection.',
  ),
  ActivityItem(
    id: 'constructive-reframe',
    title: 'Constructive Reframe',
    description: 'Grounded balanced perspectives',
    icon: 'psychology',
    colorClass: 'neutral',
    category: 'reflection',
    durationMinutes: 5,
    details:
        'Acknowledge difficult emotions honestly, identify unhelpful automatic thoughts, explore alternative angles, and craft a balanced, realistic reframe saved to your history.',
    guidancePrompt:
        'Examine the situation and emotion first without dismissing feelings, then build a grounded balanced perspective.',
    benefitsSummary: 'Strengthens flexible perspective-taking without forced positivity.',
  ),
];

/// Resolves current catalog items cleanly, mapping legacy IDs if encountered.
ActivityItem resolveCatalogActivityById(String id) {
  final direct = activityCatalog.where((a) => a.id == id).toList();
  if (direct.isNotEmpty) return direct.first;

  switch (id) {
    case 'guided-breathing':
      return activityCatalog.firstWhere((a) => a.id == 'calm-flow');
    case 'mindful-meditation':
    case 'focus-reset':
      return activityCatalog.firstWhere((a) => a.id == 'focus-meditation');
    case 'voice-journaling':
      return activityCatalog.firstWhere((a) => a.id == 'reflective-journaling');
    case 'cognitive-reflection':
      return activityCatalog.firstWhere((a) => a.id == 'constructive-reframe');
    default:
      return activityCatalog.first;
  }
}

