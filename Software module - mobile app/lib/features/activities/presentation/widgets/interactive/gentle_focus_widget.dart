import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

class _GentleLevelSpec {
  final int level;
  final int cols;
  final int totalTiles;
  final List<String> targets;
  final List<String> decoys;
  final bool requireOrder;
  final bool reshuffleOnPaceExpiry;
  final int basePaceSeconds;
  final String subtitle;

  const _GentleLevelSpec({
    required this.level,
    required this.cols,
    required this.totalTiles,
    required this.targets,
    required this.decoys,
    required this.requireOrder,
    required this.reshuffleOnPaceExpiry,
    required this.basePaceSeconds,
    required this.subtitle,
  });
}

class GentleFocusGameWidget extends StatefulWidget {
  final Function(int durationSeconds) onFinish;
  final GameDifficulty difficulty;
  final int personalBestScore;
  final int initialUnlockedLevel;
  final ValueChanged<int>? onLevelUnlocked;
  final Function(int durationSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;

  const GentleFocusGameWidget({
    super.key,
    required this.onFinish,
    this.difficulty = GameDifficulty.gentle,
    this.personalBestScore = 0,
    this.initialUnlockedLevel = 1,
    this.onLevelUnlocked,
    this.onCompleteWithMetrics,
  });

  @override
  State<GentleFocusGameWidget> createState() => _GentleFocusGameWidgetState();
}

class _GentleFocusGameWidgetState extends State<GentleFocusGameWidget>
    with SingleTickerProviderStateMixin {
  static const List<_GentleLevelSpec> _levels = [
    _GentleLevelSpec(
      level: 1,
      cols: 4,
      totalTiles: 16,
      targets: ['🪷', '✨', '💎'],
      decoys: ['🌿', '🍃', '💧', '🌱', '🍀', '🌾'],
      requireOrder: false,
      reshuffleOnPaceExpiry: false,
      basePaceSeconds: 28,
      subtitle: 'Warm-Up • Find 3 symbols in any order',
    ),
    _GentleLevelSpec(
      level: 2,
      cols: 4,
      totalTiles: 16,
      targets: ['💠', '🌸', '⭐', '🦋'],
      decoys: ['🔷', '🔹', '🌺', '🌼', '🌟', '🌿', '🪲', '🍃'],
      requireOrder: false,
      reshuffleOnPaceExpiry: false,
      basePaceSeconds: 26,
      subtitle: 'Visual Filter • Spot subtle targets amid similar distractors',
    ),
    _GentleLevelSpec(
      level: 3,
      cols: 4,
      totalTiles: 20,
      targets: ['💎', '🪷', '🌙', '🕊️'],
      decoys: ['🔷', '🔹', '🌺', '🌸', '🥐', '🪶', '🍃', '🌿'],
      requireOrder: true,
      reshuffleOnPaceExpiry: false,
      basePaceSeconds: 26,
      subtitle: 'Sequence Challenge • Tap targets strictly in shown order',
    ),
    _GentleLevelSpec(
      level: 4,
      cols: 5,
      totalTiles: 25,
      targets: ['💠', '⭐', '🌸', '🐚'],
      decoys: ['🔷', '🔹', '🌟', '✨', '🌺', '🌼', '🪨', '🪵', '🍃', '🌿'],
      requireOrder: true,
      reshuffleOnPaceExpiry: true,
      basePaceSeconds: 24,
      subtitle: 'Active Scan • Ordered sequence + gentle shift if timer elapses',
    ),
    _GentleLevelSpec(
      level: 5,
      cols: 5,
      totalTiles: 25,
      targets: ['🪷', '💎', '🦋', '🌙', '☀️'],
      decoys: ['🌺', '🌸', '🔷', '💠', '🪲', '🌿', '⭐', '🌟', '💧', '🍃'],
      requireOrder: true,
      reshuffleOnPaceExpiry: true,
      basePaceSeconds: 22,
      subtitle: 'Master Focus • 5-step sequence amid dense lookalike distractors',
    ),
  ];

  Timer? _timer;
  late AnimationController _distractorController;

  int _elapsedSeconds = 0;
  int _roundSecondsRemaining = 28;
  int _level = 1;
  late int _highestUnlocked;
  int _score = 0;
  int _totalTaps = 0;
  int _correctTaps = 0;
  int _streak = 0;
  bool _isPaused = false;
  bool _isCompleted = false;
  String? _statusHint;
  int? _wrongFlashIndex;

  late List<String> _boardTiles;
  late List<String> _orderedTargets;
  final Set<int> _foundIndices = {};
  int _nextOrderCursor = 0;

  @override
  void initState() {
    super.initState();
    _highestUnlocked = widget.initialUnlockedLevel.clamp(1, _levels.length);
    _distractorController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _setupLevel(1, resetSession: true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _distractorController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  _GentleLevelSpec get _spec => _levels[(_level - 1).clamp(0, _levels.length - 1)];

  int _paceWindowFor(_GentleLevelSpec spec) {
    switch (widget.difficulty) {
      case GameDifficulty.gentle:
        return spec.basePaceSeconds + 8;
      case GameDifficulty.balanced:
        return spec.basePaceSeconds;
      case GameDifficulty.deepFocus:
        return max(12, spec.basePaceSeconds - 5);
    }
  }

  int get _accuracyPercent =>
      _totalTaps > 0 ? ((_correctTaps / _totalTaps) * 100).round().clamp(0, 100) : 100;

  int get _maxPossibleScore => 320;

  void _onTick() {
    if (!mounted || _isPaused || _isCompleted) return;
    setState(() {
      _elapsedSeconds++;
      if (_roundSecondsRemaining > 0) {
        _roundSecondsRemaining--;
      } else if (_spec.reshuffleOnPaceExpiry &&
          _foundIndices.length < _orderedTargets.length) {
        _reshuffleUnfoundPositions();
        _roundSecondsRemaining = _paceWindowFor(_spec);
        _statusHint =
            'Board gently shifted! Keep calm and find ${_spec.requireOrder ? _orderedTargets[_nextOrderCursor] : 'remaining targets'}.';
      }
    });
  }

  void _reshuffleUnfoundPositions() {
    final rand = Random();
    final unfoundPositions = <int>[];
    final unfoundSymbols = <String>[];
    for (int i = 0; i < _boardTiles.length; i++) {
      if (!_foundIndices.contains(i)) {
        unfoundPositions.add(i);
        unfoundSymbols.add(_boardTiles[i]);
      }
    }
    unfoundSymbols.shuffle(rand);
    for (int i = 0; i < unfoundPositions.length; i++) {
      _boardTiles[unfoundPositions[i]] = unfoundSymbols[i];
    }
  }

  void _setupLevel(int level, {bool resetSession = false}) {
    final targetLevel = level.clamp(1, _levels.length);
    final spec = _levels[targetLevel - 1];
    final rand = Random();

    final items = <String>[...spec.targets];
    while (items.length < spec.totalTiles) {
      items.add(spec.decoys[items.length % spec.decoys.length]);
    }
    items.shuffle(rand);

    setState(() {
      if (resetSession) {
        _elapsedSeconds = 0;
        _score = 0;
        _totalTaps = 0;
        _correctTaps = 0;
        _streak = 0;
        _isCompleted = false;
        _isPaused = false;
      }
      _level = targetLevel;
      _orderedTargets = List<String>.from(spec.targets);
      _boardTiles = items;
      _foundIndices.clear();
      _nextOrderCursor = 0;
      _wrongFlashIndex = null;
      _roundSecondsRemaining = _paceWindowFor(spec);
      _statusHint = spec.subtitle;
    });
  }

  void _togglePause() {
    setState(() => _isPaused = !_isPaused);
    if (_isPaused) {
      _distractorController.stop();
    } else {
      _distractorController.repeat();
    }
  }

  void _handleTileTap(int index) {
    if (_isPaused || _isCompleted || _foundIndices.contains(index)) return;
    final symbol = _boardTiles[index];
    final spec = _spec;
    _totalTaps++;

    final isValidHit = spec.requireOrder
        ? (_nextOrderCursor < _orderedTargets.length &&
            symbol == _orderedTargets[_nextOrderCursor])
        : (_orderedTargets.contains(symbol) &&
            !_foundIndices.any((idx) => _boardTiles[idx] == symbol));

    if (isValidHit) {
      _correctTaps++;
      _streak++;
      final diffMult = switch (widget.difficulty) {
        GameDifficulty.gentle => 10,
        GameDifficulty.balanced => 14,
        GameDifficulty.deepFocus => 18,
      };
      final int hitPoints = diffMult + min<int>(10, (_streak - 1) * 2);

      setState(() {
        _foundIndices.add(index);
        _wrongFlashIndex = null;
        if (spec.requireOrder) {
          _nextOrderCursor++;
        }
        _score += hitPoints;

        final doneLevel = _foundIndices.length >= _orderedTargets.length;
        if (doneLevel) {
          final paceBonus = _roundSecondsRemaining > 0 ? 15 : 5;
          _score += paceBonus;
          final nextUnlocked = min(_levels.length, _level + 1);
          if (nextUnlocked > _highestUnlocked) {
            _highestUnlocked = nextUnlocked;
            widget.onLevelUnlocked?.call(_highestUnlocked);
          }

          if (_level >= _levels.length) {
            _isCompleted = true;
            _statusHint =
                'All ${_levels.length} Focus Levels cleared at $_accuracyPercent% accuracy!';
          } else {
            _statusHint =
                'Level $_level cleared (+$paceBonus pace bonus)! Advancing to Level ${_level + 1}...';
          }
        } else {
          final remaining = _orderedTargets.length - _foundIndices.length;
          _statusHint = spec.requireOrder
              ? 'Great! Next in sequence: ${_orderedTargets[_nextOrderCursor]} ($remaining left)'
              : 'Found $symbol ($remaining left in Level $_level)';
        }
      });

      if (_foundIndices.length >= _orderedTargets.length &&
          _level < _levels.length) {
        Future.delayed(const Duration(milliseconds: 560), () {
          if (mounted && !_isCompleted && !_isPaused) {
            _setupLevel(_level + 1);
          }
        });
      }
    } else {
      setState(() {
        _streak = 0;
        _wrongFlashIndex = index;
        if (spec.requireOrder && _orderedTargets.contains(symbol)) {
          _statusHint =
              'Out of order — tap ${_orderedTargets[_nextOrderCursor]} next.';
        } else {
          _statusHint =
              'Distractor tile — take a slow scan cleanly without rushing.';
        }
      });
    }
  }

  void _finishGame() {
    final secs = max(_elapsedSeconds, 12);
    final metrics = GameResultMetrics(
      score: _score.clamp(20, _maxPossibleScore),
      maxScore: _maxPossibleScore,
      difficulty: widget.difficulty,
      levelReached: _level,
      highlightLabel: 'Lv $_level/${_levels.length} • $_accuracyPercent% Acc',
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
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final spec = _spec;
    final bestDisplay = max(widget.personalBestScore, _score);

    if (_isCompleted) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          WellnessGameHeader(
            modeLabel: 'Gentle Focus',
            elapsedSeconds: _elapsedSeconds,
            score: _score,
            progressText: 'Acc $_accuracyPercent%',
            difficulty: widget.difficulty,
          ),
          const SizedBox(height: 12),
          GameCompletionBanner(
            metrics: GameResultMetrics(
              score: _score.clamp(20, _maxPossibleScore),
              maxScore: _maxPossibleScore,
              difficulty: widget.difficulty,
              levelReached: _levels.length,
              highlightLabel:
                  'Cleared All ${_levels.length} Levels • $_accuracyPercent% Accuracy',
            ),
            elapsedSeconds: _elapsedSeconds,
            onReplay: () => _setupLevel(1, resetSession: true),
            onClaimAndFinish: _finishGame,
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessGameHeader(
          modeLabel: 'Gentle Focus',
          elapsedSeconds: _elapsedSeconds,
          score: _score,
          progressText:
              'Lv $_level/${_levels.length} • Acc $_accuracyPercent%',
          difficulty: widget.difficulty,
          onStepOut: (_level > 1 || _correctTaps > 0) ? _finishGame : null,
        ),
        const SizedBox(height: 8),

        // Personal Best + Unlocked Level Selector Strip
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                'Best: $bestDisplay • Pace: ${_roundSecondsRemaining}s',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ),
            Wrap(
              spacing: 4,
              children: _levels.map((lvl) {
                final unlocked = lvl.level <= _highestUnlocked;
                final active = lvl.level == _level;
                return GestureDetector(
                  key: Key('gf_level_${lvl.level}'),
                  onTap: unlocked ? () => _setupLevel(lvl.level) : null,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.primary
                          : (unlocked
                              ? AppColors.primary.withValues(alpha: 0.12)
                              : (isDark
                                  ? AppColors.darkSurface
                                  : const Color(0xFFE5E7EB))),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      unlocked ? 'L${lvl.level}' : '🔒${lvl.level}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: active
                            ? Colors.white
                            : (unlocked
                                ? AppColors.primary
                                : AppColors.textMuted),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Target Bar (Ordered Sequence vs Any Order)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : const Color(0xFFF1F7FF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? AppColors.darkDivider : const Color(0xFFD0E3FA),
            ),
          ),
          child: Column(
            children: [
              Text(
                spec.requireOrder ? 'Tap Strictly In Order:' : 'Find All Targets:',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: List.generate(_orderedTargets.length, (i) {
                  final sym = _orderedTargets[i];
                  final done = spec.requireOrder
                      ? i < _nextOrderCursor
                      : _foundIndices.any((idx) => _boardTiles[idx] == sym);
                  final isCurrent = spec.requireOrder && i == _nextOrderCursor;
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: done
                          ? const Color(0xFF10B981).withValues(alpha: 0.20)
                          : (isCurrent
                              ? AppColors.primary.withValues(alpha: 0.18)
                              : Colors.transparent),
                      borderRadius: BorderRadius.circular(10),
                      border: isCurrent
                          ? Border.all(color: AppColors.primary, width: 1.4)
                          : null,
                    ),
                    child: Text(
                      spec.requireOrder ? '${i + 1}.$sym' : sym,
                      style: TextStyle(
                        fontSize: 15,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        if (_statusHint != null) ...[
          const SizedBox(height: 6),
          Text(
            _statusHint!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 10),

        // Interactive Board + Distractor Layer + Pause Veil
        Stack(
          children: [
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _boardTiles.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: spec.cols,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemBuilder: (context, index) {
                final symbol = _boardTiles[index];
                final isFound = _foundIndices.contains(index);
                final isWrong = _wrongFlashIndex == index;
                return GestureDetector(
                  key: Key('gf_tile_$index'),
                  onTap: () => _handleTileTap(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: isFound
                          ? const Color(0xFF10B981).withValues(alpha: 0.24)
                          : (isWrong
                              ? AppColors.errorRed.withValues(alpha: 0.16)
                              : (isDark
                                  ? AppColors.darkSurface
                                  : Colors.white)),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isFound
                            ? const Color(0xFF10B981)
                            : (isWrong
                                ? AppColors.errorRed
                                : (isDark
                                    ? AppColors.darkDivider
                                    : const Color(0xFFD6E5F7))),
                        width: isFound || isWrong ? 2.0 : 1.0,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        symbol,
                        style: TextStyle(fontSize: spec.cols >= 5 ? 19 : 22),
                      ),
                    ),
                  ),
                );
              },
            ),
            if (!_isPaused &&
                !reducedMotion &&
                (widget.difficulty == GameDifficulty.deepFocus || _level >= 4))
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _distractorController,
                    builder: (_, __) {
                      final t = _distractorController.value * 2 * pi;
                      return Stack(
                        children: List.generate(4, (i) {
                          final dx = 0.5 + 0.38 * sin(t + i * 1.57);
                          final dy = 0.5 + 0.34 * cos(t * 0.85 + i * 1.9);
                          return Align(
                            alignment: Alignment(dx * 2 - 1, dy * 2 - 1),
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFFFDE68A)
                                    .withValues(alpha: 0.34),
                              ),
                            ),
                          );
                        }),
                      );
                    },
                  ),
                ),
              ),
            if (_isPaused)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: (isDark ? AppColors.darkBackground : Colors.white)
                        .withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.pause_circle_rounded,
                          size: 40, color: AppColors.primary),
                      const SizedBox(height: 6),
                      const Text(
                        'Game Paused',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: _togglePause,
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(156, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                        child: const Text(
                          'Resume',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        ResponsiveActionButtons(
          actions: [
            ResponsiveActionButtonSpec(
              key: const Key('gf_pause_btn'),
              label: _isPaused ? 'Resume' : 'Pause',
              icon: _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              onPressed: _togglePause,
              variant: ResponsiveButtonVariant.outlined,
            ),
            ResponsiveActionButtonSpec(
              key: const Key('gf_restart_btn'),
              label: 'Restart',
              icon: Icons.refresh_rounded,
              onPressed: () => _setupLevel(1, resetSession: true),
              variant: ResponsiveButtonVariant.outlined,
            ),
            ResponsiveActionButtonSpec(
              label: 'Save Progress & Finish',
              icon: Icons.check_circle_outline_rounded,
              onPressed:
                  (_correctTaps > 0 || _level > 1) ? _finishGame : null,
              variant: ResponsiveButtonVariant.primary,
            ),
          ],
        ),
      ],
    );
  }
}
