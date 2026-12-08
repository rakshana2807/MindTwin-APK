import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

class _EscapeChamber {
  final int level;
  final String title;
  final String categoryLabel;
  final String prompt;
  final String hint;
  final bool isGridTap;
  final int? targetGridIndex;
  final List<String> options;
  final int correctOptionIndex;

  const _EscapeChamber({
    required this.level,
    required this.title,
    required this.categoryLabel,
    required this.prompt,
    required this.hint,
    this.isGridTap = false,
    this.targetGridIndex,
    this.options = const [],
    this.correctOptionIndex = 0,
  });
}

class LogicEscapeWidget extends StatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final Function(int elapsedSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final GameDifficulty difficulty;
  final int personalBestScore;
  final int initialUnlockedLevel;
  final ValueChanged<int>? onLevelUnlocked;

  const LogicEscapeWidget({
    super.key,
    required this.onFinish,
    this.onCompleteWithMetrics,
    this.difficulty = GameDifficulty.gentle,
    this.personalBestScore = 0,
    this.initialUnlockedLevel = 1,
    this.onLevelUnlocked,
  });

  @override
  State<LogicEscapeWidget> createState() => _LogicEscapeWidgetState();
}

class _LogicEscapeWidgetState extends State<LogicEscapeWidget> {
  late List<_EscapeChamber> _chambers;
  int _currentIdx = 0;
  late int _highestUnlocked;
  int _solvedCount = 0;
  int _attempts = 0;
  bool _showHint = false;
  bool _isPaused = false;
  bool _isCompleted = false;
  late bool _reducedMotion;
  bool _motionInitialized = false;
  String? _statusNote;
  int _elapsedSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _chambers = _buildChambers(widget.difficulty);
    _highestUnlocked = widget.initialUnlockedLevel.clamp(1, _chambers.length);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isPaused && !_isCompleted && mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_motionInitialized) {
      _reducedMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      _motionInitialized = true;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<_EscapeChamber> _buildChambers(GameDifficulty diff) {
    if (diff == GameDifficulty.gentle) {
      return const [
        _EscapeChamber(
          level: 1,
          title: 'Chamber 1: Number Bridge',
          categoryLabel: 'Number Sequence',
          prompt: 'Find the missing step on the bridge:\n4  •  8  •  12  •  16  •  ?',
          hint: 'Each stone increases by +4.',
          options: ['18', '20', '22', '24'],
          correctOptionIndex: 1,
        ),
        _EscapeChamber(
          level: 2,
          title: 'Chamber 2: Garden Scale',
          categoryLabel: 'Visual Reasoning',
          prompt: '☀️ + ☀️ = 10\n☀️ + 🌿 = 8\nWhat value balances 🌿?',
          hint: 'First find ☀️ from ☀️ + ☀️ = 10.',
          options: ['2', '3', '4', '5'],
          correctOptionIndex: 1,
        ),
        _EscapeChamber(
          level: 3,
          title: 'Chamber 3: Sanctuary Path',
          categoryLabel: 'Spatial Logic',
          prompt: 'Start on tile #1 (top-left of 3x3).\nMove 1 Right, then 2 Down.\nTap the destination stone.',
          hint: 'Top-left (0) + 1 Right = (1), then +2 rows down = index 7.',
          isGridTap: true,
          targetGridIndex: 7,
        ),
        _EscapeChamber(
          level: 4,
          title: 'Chamber 4: Quiet Lock',
          categoryLabel: 'Deductive Riddle',
          prompt: 'Unlock the final gate:\n• Both digits are even\n• Their sum is 10\n• The first digit is smaller than 5',
          hint: 'Check pairs of even numbers summing to 10.',
          options: ['46', '64', '29', '55'],
          correctOptionIndex: 0,
        ),
      ];
    } else if (diff == GameDifficulty.balanced) {
      return const [
        _EscapeChamber(
          level: 1,
          title: 'Chamber 1: Number Bridge',
          categoryLabel: 'Number Sequence',
          prompt: 'Decode the growing cadence:\n2  •  5  •  10  •  17  •  ?',
          hint: 'Look at the gaps between steps: +3, +5, +7, ...',
          options: ['24', '26', '27', '29'],
          correctOptionIndex: 1,
        ),
        _EscapeChamber(
          level: 2,
          title: 'Chamber 2: Garden Scale',
          categoryLabel: 'Visual Reasoning',
          prompt: '🌙 + 🌙 = 14\n🌙 + 🪷 = 11\n🪷 + 💧 = 9\nWhat equals 💧?',
          hint: 'Solve 🌙 = 7 first, then 🪷, then 💧.',
          options: ['4', '5', '6', '7'],
          correctOptionIndex: 1,
        ),
        _EscapeChamber(
          level: 3,
          title: 'Chamber 3: Sanctuary Path',
          categoryLabel: 'Spatial Logic',
          prompt: 'Start on center stone (#5 in 3x3).\nMove 1 Left, 1 Up, then 2 Right.\nTap the final stone.',
          hint: 'Center (4) -> Left (3) -> Up (0) -> 2 Right = top-right (2).',
          isGridTap: true,
          targetGridIndex: 2,
        ),
        _EscapeChamber(
          level: 4,
          title: 'Chamber 4: Quiet Lock',
          categoryLabel: 'Deductive Riddle',
          prompt: 'Choose the code matching ALL clues:\n• Middle digit equals sum of outer two\n• All digits unique\n• Last digit is odd',
          hint: 'Outer two digits added together must produce the middle digit.',
          options: ['275', '364', '142', '483'],
          correctOptionIndex: 0,
        ),
      ];
    }

    return const [
      _EscapeChamber(
        level: 1,
        title: 'Chamber 1: Number Bridge',
        categoryLabel: 'Number Sequence',
        prompt: 'Solve the alternating sequence:\n3  •  6  •  12  •  15  •  30  •  ?',
        hint: 'Notice the rhythm: ×2, +3, ×2, +3, ...',
        options: ['33', '45', '60', '36'],
        correctOptionIndex: 0,
      ),
      _EscapeChamber(
        level: 2,
        title: 'Chamber 2: Garden Scale',
        categoryLabel: 'Visual Reasoning',
        prompt: '💎 × 2 = 16\n💎 + 🌟 = 13\n🌟 × 🍃 = 15\nWhat equals 🍃?',
        hint: 'First find 💎 = 8, then 🌟 = 5.',
        options: ['2', '3', '4', '6'],
        correctOptionIndex: 1,
      ),
      _EscapeChamber(
        level: 3,
        title: 'Chamber 3: Sanctuary Path',
        categoryLabel: 'Spatial Logic',
        prompt: 'Start on bottom-left (#7 in 3x3).\nMove 2 Up, 2 Right, then 1 Down.\nTap the destination stone.',
        hint: 'Bottom-left (6) -> 2 Up (0) -> 2 Right (2) -> 1 Down (5).',
        isGridTap: true,
        targetGridIndex: 5,
      ),
      _EscapeChamber(
        level: 4,
        title: 'Chamber 4: Quiet Lock',
        categoryLabel: 'Deductive Riddle',
        prompt: 'Unlock the final vault:\n• Product of digits is 24\n• Sum of digits is 11\n• Digits are ascending',
        hint: 'Check ascending triples multiplying to 24.',
        options: ['234', '236', '138', '246'],
        correctOptionIndex: 1,
      ),
    ];
  }

  void _restart() {
    setState(() {
      _currentIdx = 0;
      _solvedCount = 0;
      _attempts = 0;
      _showHint = false;
      _isPaused = false;
      _isCompleted = false;
      _statusNote = null;
      _elapsedSeconds = 0;
    });
  }

  void _handleAnswerCorrect() {
    final nextUnlocked = min(_chambers.length, _currentIdx + 2);
    if (nextUnlocked > _highestUnlocked) {
      _highestUnlocked = nextUnlocked;
      widget.onLevelUnlocked?.call(_highestUnlocked);
    }

    if (_currentIdx + 1 >= _chambers.length) {
      setState(() {
        _solvedCount = _chambers.length;
        _isCompleted = true;
        _statusNote = null;
      });
    } else {
      setState(() {
        _solvedCount = max(_solvedCount, _currentIdx + 1);
        _currentIdx++;
        _showHint = false;
        _statusNote = 'Chamber unlocked! Advancing calmly...';
      });
    }
  }

  void _handleOptionTap(int optionIndex) {
    if (_isPaused || _isCompleted) return;
    final chamber = _chambers[_currentIdx];
    setState(() => _attempts++);
    if (optionIndex == chamber.correctOptionIndex) {
      _handleAnswerCorrect();
    } else {
      setState(() {
        _statusNote = 'Check the hint or try another reasoning step.';
      });
    }
  }

  void _handleGridTap(int cellIndex) {
    if (_isPaused || _isCompleted) return;
    final chamber = _chambers[_currentIdx];
    setState(() => _attempts++);
    if (cellIndex == chamber.targetGridIndex) {
      _handleAnswerCorrect();
    } else {
      setState(() {
        _statusNote = 'Count each step carefully from the starting stone.';
      });
    }
  }

  GameResultMetrics _buildMetrics() {
    final acc = _attempts > 0
        ? ((_chambers.length / _attempts) * 100).round().clamp(45, 100)
        : 100;
    final speedBonus = max(0, 10 - (_elapsedSeconds ~/ 25));
    final score = ((acc * 0.9) + speedBonus).round().clamp(50, 100);
    return GameResultMetrics(
      score: score,
      maxScore: 100,
      difficulty: widget.difficulty,
      levelReached: _highestUnlocked,
      highlightLabel: '$_highestUnlocked/${_chambers.length} chambers unlocked',
    );
  }

  void _submitCompletion() {
    final m = _buildMetrics();
    if (widget.onCompleteWithMetrics != null) {
      widget.onCompleteWithMetrics!(_elapsedSeconds, m);
    } else {
      widget.onFinish(_elapsedSeconds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chamber = _chambers[_currentIdx];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessGameHeader(
          modeLabel: 'Logic Escape',
          elapsedSeconds: _elapsedSeconds,
          score: (_solvedCount * 25),
          progressText: 'Chamber ${_currentIdx + 1}/${_chambers.length}',
          difficulty: widget.difficulty,
          onStepOut: _submitCompletion,
        ),
        const SizedBox(height: 10),
        WellnessGameControlsBar(
          isPaused: _isPaused,
          reducedMotion: _reducedMotion,
          personalBestScore: widget.personalBestScore,
          onTogglePause: _isCompleted
              ? null
              : () => setState(() => _isPaused = !_isPaused),
          onRestart: _restart,
          onToggleReducedMotion: () =>
              setState(() => _reducedMotion = !_reducedMotion),
        ),
        const SizedBox(height: 12),
        if (_isCompleted) ...[
          GameCompletionBanner(
            metrics: _buildMetrics(),
            elapsedSeconds: _elapsedSeconds,
            onReplay: _restart,
            onClaimAndFinish: _submitCompletion,
          ),
        ] else if (_isPaused) ...[
          GamePausedNoticeCard(
            onResume: () => setState(() => _isPaused = false),
          ),
        ] else ...[
          // Unlocked chamber progression bar
          Row(
            children: List.generate(_chambers.length, (i) {
              final levelNum = i + 1;
              final unlocked = levelNum <= _highestUnlocked;
              final active = i == _currentIdx;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: unlocked
                        ? () => setState(() {
                              _currentIdx = i;
                              _showHint = false;
                              _statusNote = null;
                            })
                        : null,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.primary
                            : unlocked
                                ? const Color(0xFF10B981).withOpacity(0.14)
                                : (isDark
                                    ? AppColors.darkSurface
                                    : const Color(0xFFF3F4F6)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            unlocked
                                ? (active
                                    ? Icons.lock_open_rounded
                                    : Icons.check_circle_outline_rounded)
                                : Icons.lock_outline_rounded,
                            size: 13,
                            color: active
                                ? Colors.white
                                : unlocked
                                    ? const Color(0xFF059669)
                                    : AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$levelNum',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? Colors.white
                                  : unlocked
                                      ? const Color(0xFF059669)
                                      : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${chamber.title} • ${chamber.categoryLabel}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  chamber.prompt,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_statusNote != null) ...[
            Text(
              _statusNote!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF059669),
              ),
            ),
            const SizedBox(height: 6),
          ],
          if (_showHint)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                chamber.hint,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _showHint = true),
                icon: const Icon(Icons.lightbulb_outline_rounded, size: 16),
                label: const Text('Show Clue'),
              ),
            ),
          if (chamber.isGridTap)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 230),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 9,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemBuilder: (context, idx) => ElevatedButton(
                    key: Key('escape_grid_$idx'),
                    onPressed: () => _handleGridTap(idx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isDark ? AppColors.darkCard : Colors.white,
                      foregroundColor: AppColors.textPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      '#${idx + 1}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final cellW = ((constraints.maxWidth - 10) / 2).clamp(90.0, 400.0);
                final aspect = (cellW / 48.0).clamp(1.75, 2.5);
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: chamber.options.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: aspect,
                  ),
                  itemBuilder: (context, idx) => OutlinedButton(
                    key: Key('escape_option_$idx'),
                    onPressed: () => _handleOptionTap(idx),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      chamber.options[idx],
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ],
    );
  }
}
