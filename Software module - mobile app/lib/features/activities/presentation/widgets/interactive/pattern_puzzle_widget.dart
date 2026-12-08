import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

class PatternPuzzleWidget extends StatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final Function(int elapsedSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final GameDifficulty difficulty;

  const PatternPuzzleWidget({
    super.key,
    required this.onFinish,
    this.onCompleteWithMetrics,
    this.difficulty = GameDifficulty.gentle,
  });

  @override
  State<PatternPuzzleWidget> createState() => _PatternPuzzleWidgetState();
}

class _PatternRound {
  final int id;
  final String category;
  final List<String> sequence;
  final List<String> options;
  final String correctAnswer;
  final String explanation;

  const _PatternRound({
    required this.id,
    required this.category,
    required this.sequence,
    required this.options,
    required this.correctAnswer,
    required this.explanation,
  });
}

class _PatternPuzzleWidgetState extends State<PatternPuzzleWidget> {
  static const List<_PatternRound> _allRounds = [
    _PatternRound(
      id: 1,
      category: 'Rhythmic Elements',
      sequence: ['🟣', '🔵', '🟣', '🔵', '🟣'],
      options: ['🟢', '🟣', '🔵', '🟡'],
      correctAnswer: '🔵',
      explanation: 'Alternating sequence: Purple followed by Blue.',
    ),
    _PatternRound(
      id: 2,
      category: 'Celestial Cycle',
      sequence: ['🌙', '⭐', '⭐', '🌙', '⭐'],
      options: ['⭐', '🌙', '☀️', '🕊️'],
      correctAnswer: '⭐',
      explanation: 'Cycle repeats: 1 Moon followed by 2 Stars.',
    ),
    _PatternRound(
      id: 3,
      category: 'Botanical Bloom',
      sequence: ['🌱', '🌿', '🌸', '🌱', '🌿'],
      options: ['🌿', '🌱', '🌸', '☀️'],
      correctAnswer: '🌸',
      explanation: 'Growth progression: Sprout, Leaf, Blossom.',
    ),
    _PatternRound(
      id: 4,
      category: 'Daylight Rhythm',
      sequence: ['🌅', '☀️', '🌇', '🌙', '🌅', '☀️'],
      options: ['🌙', '🌇', '⭐', '🌅'],
      correctAnswer: '🌇',
      explanation: 'Dawn, Noon, Sunset, Night cycle.',
    ),
    _PatternRound(
      id: 5,
      category: 'Water & Calm',
      sequence: ['💧', '💧', '🌊', '💧', '💧', '🌊', '💧'],
      options: ['💧', '🌊', '☁️', '🫧'],
      correctAnswer: '💧',
      explanation: 'Two calm droplets precede every gentle wave.',
    ),
    _PatternRound(
      id: 6,
      category: 'Seasonal Harmony',
      sequence: ['🌸', '☀️', '🍂', '❄️', '🌸', '☀️', '🍂'],
      options: ['🌸', '☀️', '❄️', '🌿'],
      correctAnswer: '❄️',
      explanation: 'Spring blossom, summer sun, autumn leaf, winter snow.',
    ),
    _PatternRound(
      id: 7,
      category: 'Mirror Symmetry',
      sequence: ['🟣', '🟢', '🔵', '🔵', '🟢'],
      options: ['🟣', '🔵', '🟢', '🟡'],
      correctAnswer: '🟣',
      explanation: 'Mirror reflection outward from the center pair.',
    ),
    _PatternRound(
      id: 8,
      category: 'Breathing Cadence',
      sequence: ['🫧', '🫧', '🫧', '🪷', '🫧', '🫧', '🫧'],
      options: ['🫧', '🪷', '🌸', '✨'],
      correctAnswer: '🪷',
      explanation: 'Three steady breaths followed by a centering lotus pause.',
    ),
  ];

  late List<_PatternRound> _rounds;
  int _currentRoundIdx = 0;
  String? _selectedOption;
  bool? _isCorrect;
  String? _hiddenDistractor;
  int _correctCount = 0;
  int _streak = 0;
  int _points = 0;
  bool _isCompleted = false;
  int _elapsedSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _initSession();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isCompleted && mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  void _initSession() {
    final count = switch (widget.difficulty) {
      GameDifficulty.gentle => 4,
      GameDifficulty.balanced => 6,
      GameDifficulty.deepFocus => 8,
    };
    _rounds = _allRounds.take(count).toList();
    _currentRoundIdx = 0;
    _selectedOption = null;
    _isCorrect = null;
    _hiddenDistractor = null;
    _correctCount = 0;
    _streak = 0;
    _points = 0;
    _isCompleted = false;
    _elapsedSeconds = 0;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _useHint() {
    if (_hiddenDistractor != null || _selectedOption != null) return;
    final round = _rounds[_currentRoundIdx];
    final wrong =
        round.options.firstWhere((o) => o != round.correctAnswer, orElse: () => '');
    if (wrong.isNotEmpty) {
      setState(() => _hiddenDistractor = wrong);
    }
  }

  void _selectOption(String opt) {
    if (_selectedOption != null || opt == _hiddenDistractor) return;
    final round = _rounds[_currentRoundIdx];
    final correct = opt == round.correctAnswer;
    setState(() {
      _selectedOption = opt;
      _isCorrect = correct;
      if (correct) {
        _correctCount++;
        _streak++;
        _points += 20 + min(15, (_streak - 1) * 5);
      } else {
        _streak = 0;
      }
    });
  }

  void _nextRound() {
    if (_currentRoundIdx + 1 < _rounds.length) {
      setState(() {
        _currentRoundIdx++;
        _selectedOption = null;
        _isCorrect = null;
        _hiddenDistractor = null;
      });
    } else {
      setState(() => _isCompleted = true);
    }
  }

  void _finishSession() {
    final secs = max(_elapsedSeconds, 15);
    final maxPts = _rounds.length * 25;
    final normalizedScore =
        ((_correctCount / max(1, _rounds.length)) * 100).round();
    final metrics = GameResultMetrics(
      score: max(normalizedScore, _points.clamp(0, 100)),
      maxScore: max(100, min(100, maxPts)),
      difficulty: widget.difficulty,
      levelReached: _currentRoundIdx + 1,
      highlightLabel: '$_correctCount/${_rounds.length} Patterns Solved',
    );
    if (widget.onCompleteWithMetrics != null) {
      widget.onCompleteWithMetrics!(secs, metrics);
    } else {
      widget.onFinish(secs);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final round = _rounds[_currentRoundIdx];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessGameHeader(
          modeLabel: 'Pattern Puzzle',
          elapsedSeconds: _elapsedSeconds,
          score: _points,
          progressText: 'Round ${_currentRoundIdx + 1}/${_rounds.length}',
          difficulty: widget.difficulty,
          onStepOut: _finishSession,
        ),
        const SizedBox(height: 14),
        if (_isCompleted) ...[
          GameCompletionBanner(
            metrics: GameResultMetrics(
              score: ((_correctCount / max(1, _rounds.length)) * 100).round(),
              maxScore: 100,
              difficulty: widget.difficulty,
              levelReached: _rounds.length,
              highlightLabel: '$_correctCount/${_rounds.length} Solved Calmly',
            ),
            elapsedSeconds: max(_elapsedSeconds, 15),
            onReplay: () => setState(_initSession),
            onClaimAndFinish: _finishSession,
          ),
        ] else ...[
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    round.category,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _selectedOption == null ? _useHint : null,
                  icon: const Icon(Icons.lightbulb_outline_rounded, size: 15),
                  label: const Text(
                    'Gentle Hint',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color:
                    isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB),
              ),
            ),
            child: Column(
              children: [
                Text(
                  'Complete the harmonic sequence:',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : const Color(0xFF6B7280),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ...round.sequence.map(
                        (item) => Text(item, style: const TextStyle(fontSize: 27))),
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.secondaryLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: AppColors.primary, width: 1.5),
                      ),
                      child: Center(
                        child: Text(
                          _selectedOption ?? '?',
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF24243A)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: round.options.map((opt) {
              final isHidden = opt == _hiddenDistractor;
              final isChosen = _selectedOption == opt;
              final isAnswer = opt == round.correctAnswer;

              Color borderColor =
                  isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB);
              Color bgColor = isDark ? AppColors.darkSurface : Colors.white;

              if (_selectedOption != null) {
                if (isAnswer) {
                  borderColor = const Color(0xFF10B981);
                  bgColor = const Color(0xFF10B981).withOpacity(0.18);
                } else if (isChosen) {
                  borderColor = const Color(0xFFEF4444);
                  bgColor = const Color(0xFFEF4444).withOpacity(0.16);
                }
              }

              return Opacity(
                opacity: isHidden ? 0.25 : 1.0,
                child: InkWell(
                  onTap: isHidden ? null : () => _selectOption(opt),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor, width: 2),
                    ),
                    child: Center(
                      child: Text(opt, style: const TextStyle(fontSize: 26)),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (_selectedOption != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isCorrect == true
                    ? const Color(0xFF10B981).withOpacity(0.12)
                    : const Color(0xFFF59E0B).withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    _isCorrect == true
                        ? Icons.check_circle_rounded
                        : Icons.info_outline_rounded,
                    size: 18,
                    color: _isCorrect == true
                        ? const Color(0xFF059669)
                        : const Color(0xFFD97706),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      round.explanation,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : const Color(0xFF374151),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _nextRound,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _currentRoundIdx + 1 < _rounds.length
                      ? 'Next Pattern'
                      : 'View Session Summary',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: _finishSession,
              style: TextButton.styleFrom(
                minimumSize: const Size(double.infinity, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              child: const Text(
                'Finish Practice Anytime',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
