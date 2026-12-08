import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

class _FocusSymbolTile {
  final String shapeName; // Circle, Diamond, Leaf, Star
  final IconData icon;
  final String colorName; // Violet, Mint, Coral
  final Color color;
  final bool isTarget;

  const _FocusSymbolTile({
    required this.shapeName,
    required this.icon,
    required this.colorName,
    required this.color,
    required this.isTarget,
  });
}

class _FocusRuleRound {
  final String instruction;
  final bool matchByColor;
  final String targetValue;
  final Color highlightColor;
  final List<_FocusSymbolTile> tiles;
  final int totalTargets;

  const _FocusRuleRound({
    required this.instruction,
    required this.matchByColor,
    required this.targetValue,
    required this.highlightColor,
    required this.tiles,
    required this.totalTargets,
  });
}

class FocusSwitchWidget extends StatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final Function(int elapsedSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final GameDifficulty difficulty;
  final int personalBestScore;

  const FocusSwitchWidget({
    super.key,
    required this.onFinish,
    this.onCompleteWithMetrics,
    this.difficulty = GameDifficulty.gentle,
    this.personalBestScore = 0,
  });

  @override
  State<FocusSwitchWidget> createState() => _FocusSwitchWidgetState();
}

class _FocusSwitchWidgetState extends State<FocusSwitchWidget> {
  static const int _totalRounds = 3;

  final List<_FocusRuleRound> _rounds = [];
  int _roundIdx = 0;
  final Set<int> _foundTargetIndices = {};
  int _correctTaps = 0;
  int _totalTaps = 0;
  final List<int> _responseMsList = [];

  bool _isPaused = false;
  bool _isCompleted = false;
  late bool _reducedMotion;
  bool _motionInitialized = false;
  String? _softHint;
  int _elapsedSeconds = 0;
  Timer? _clockTimer;
  final Stopwatch _reactionWatch = Stopwatch();

  @override
  void initState() {
    super.initState();
    _generateRounds();
    _reactionWatch.start();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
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
    _clockTimer?.cancel();
    _reactionWatch.stop();
    super.dispose();
  }

  void _generateRounds() {
    _rounds.clear();
    final rng = Random(widget.difficulty.index + 31);
    final tileCount = switch (widget.difficulty) {
      GameDifficulty.gentle => 6,
      GameDifficulty.balanced => 9,
      GameDifficulty.deepFocus => 12,
    };

    const shapes = [
      ('Circle', Icons.circle_rounded),
      ('Diamond', Icons.diamond_rounded),
      ('Leaf', Icons.eco_rounded),
      ('Star', Icons.star_rounded),
    ];
    const colors = [
      ('Violet', Color(0xFF8B7CF6)),
      ('Mint', Color(0xFF10B981)),
      ('Coral', Color(0xFFF97316)),
    ];

    for (var r = 0; r < _totalRounds; r++) {
      final matchByColor = r.isOdd; // Alternates shape -> color -> shape cleanly
      final targetShape = shapes[r % shapes.length];
      final targetColor = colors[(r + 1) % colors.length];
      final targetCount = tileCount ~/ 3;

      final tiles = <_FocusSymbolTile>[];
      for (var i = 0; i < tileCount; i++) {
        final shouldBeTarget = i < targetCount;
        if (matchByColor) {
          final colorEntry = shouldBeTarget
              ? targetColor
              : colors[(targetColor == colors[0] ? 1 : 0) + (i % 2) > 2
                  ? (i % 2)
                  : ((colors.indexOf(targetColor) + 1 + (i % 2)) % colors.length)];
          final shapeEntry = shapes[(i + r) % shapes.length];
          tiles.add(
            _FocusSymbolTile(
              shapeName: shapeEntry.$1,
              icon: shapeEntry.$2,
              colorName: colorEntry.$1,
              color: colorEntry.$2,
              isTarget: colorEntry.$1 == targetColor.$1,
            ),
          );
        } else {
          final shapeEntry = shouldBeTarget
              ? targetShape
              : shapes[(shapes.indexOf(targetShape) + 1 + (i % 3)) %
                  shapes.length];
          final colorEntry = colors[(i + r) % colors.length];
          tiles.add(
            _FocusSymbolTile(
              shapeName: shapeEntry.$1,
              icon: shapeEntry.$2,
              colorName: colorEntry.$1,
              color: colorEntry.$2,
              isTarget: shapeEntry.$1 == targetShape.$1,
            ),
          );
        }
      }
      tiles.shuffle(rng);

      final actualTargets = tiles.where((t) => t.isTarget).length;
      final prefix = r == 0 ? 'Current Rule' : 'RULE SWITCH';
      _rounds.add(
        _FocusRuleRound(
          instruction: matchByColor
              ? '$prefix: Tap all ${targetColor.$1} symbols (any shape)'
              : '$prefix: Tap all ${targetShape.$1} shapes (ignore color)',
          matchByColor: matchByColor,
          targetValue: matchByColor ? targetColor.$1 : targetShape.$1,
          highlightColor:
              matchByColor ? targetColor.$2 : const Color(0xFF6D28D9),
          tiles: tiles,
          totalTargets: actualTargets,
        ),
      );
    }
  }

  void _restart() {
    _generateRounds();
    _reactionWatch
      ..reset()
      ..start();
    setState(() {
      _roundIdx = 0;
      _foundTargetIndices.clear();
      _correctTaps = 0;
      _totalTaps = 0;
      _responseMsList.clear();
      _isPaused = false;
      _isCompleted = false;
      _softHint = null;
      _elapsedSeconds = 0;
    });
  }

  void _handleTileTap(int idx) {
    if (_isPaused || _isCompleted) return;
    if (_foundTargetIndices.contains(idx)) return;

    final round = _rounds[_roundIdx];
    final tile = round.tiles[idx];
    setState(() => _totalTaps++);

    if (tile.isTarget) {
      final elapsedTap = _reactionWatch.elapsedMilliseconds;
      _reactionWatch
        ..reset()
        ..start();
      _responseMsList.add(elapsedTap);
      _correctTaps++;
      _foundTargetIndices.add(idx);
      _softHint = null;

      if (_foundTargetIndices.length >= round.totalTargets) {
        if (_roundIdx + 1 >= _rounds.length) {
          setState(() => _isCompleted = true);
        } else {
          setState(() {
            _roundIdx++;
            _foundTargetIndices.clear();
            _softHint = 'Notice the new rule above!';
          });
        }
      } else {
        setState(() {});
      }
    } else {
      setState(() {
        _softHint = 'Gentle reminder: ${round.instruction}';
      });
    }
  }

  int _avgResponseMs() {
    if (_responseMsList.isEmpty) return 0;
    return (_responseMsList.reduce((a, b) => a + b) / _responseMsList.length)
        .round();
  }

  int _accuracyPercent() {
    if (_totalTaps == 0) return 100;
    return ((_correctTaps / _totalTaps) * 100).round().clamp(0, 100);
  }

  GameResultMetrics _buildMetrics() {
    final acc = _accuracyPercent();
    final avgMs = _avgResponseMs();
    final score = acc.clamp(50, 100);
    return GameResultMetrics(
      score: score,
      maxScore: 100,
      difficulty: widget.difficulty,
      levelReached: _roundIdx + 1,
      highlightLabel: '$acc% accuracy • ${avgMs}ms avg response',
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
    final round = _rounds[_roundIdx];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessGameHeader(
          modeLabel: 'Focus Switch',
          elapsedSeconds: _elapsedSeconds,
          score: _accuracyPercent(),
          progressText: 'Rule ${_roundIdx + 1}/$_totalRounds',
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
              : () {
                  setState(() => _isPaused = !_isPaused);
                  if (_isPaused) {
                    _reactionWatch.stop();
                  } else {
                    _reactionWatch.start();
                  }
                },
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
            onResume: () {
              setState(() => _isPaused = false);
              _reactionWatch.start();
            },
          ),
        ] else ...[
          Container(
            key: const Key('focus_switch_rule_banner'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: round.highlightColor.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: round.highlightColor.withOpacity(0.45),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.swap_horiz_rounded,
                    color: round.highlightColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    round.instruction,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '${_foundTargetIndices.length}/${round.totalTargets}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: round.highlightColor,
                  ),
                ),
              ],
            ),
          ),
          if (_softHint != null) ...[
            const SizedBox(height: 8),
            Text(
              _softHint!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: round.tiles.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.15,
            ),
            itemBuilder: (context, idx) {
              final tile = round.tiles[idx];
              final found = _foundTargetIndices.contains(idx);
              return InkWell(
                key: Key('focus_tile_$idx'),
                onTap: () => _handleTileTap(idx),
                borderRadius: BorderRadius.circular(14),
                child: AnimatedContainer(
                  duration: Duration(milliseconds: _reducedMotion ? 0 : 160),
                  decoration: BoxDecoration(
                    color: found
                        ? const Color(0xFF10B981).withOpacity(0.16)
                        : (isDark ? AppColors.darkSurface : Colors.white),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: found
                          ? const Color(0xFF10B981)
                          : (isDark
                              ? AppColors.darkDivider
                              : const Color(0xFFE5E7EB)),
                      width: found ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      found ? Icons.check_rounded : tile.icon,
                      size: 28,
                      color: found ? const Color(0xFF10B981) : tile.color,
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
