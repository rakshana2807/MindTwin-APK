import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

class MemoryMatrixWidget extends StatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final Function(int elapsedSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final GameDifficulty difficulty;
  final int personalBestScore;

  const MemoryMatrixWidget({
    super.key,
    required this.onFinish,
    this.onCompleteWithMetrics,
    this.difficulty = GameDifficulty.gentle,
    this.personalBestScore = 0,
  });

  @override
  State<MemoryMatrixWidget> createState() => _MemoryMatrixWidgetState();
}

enum _MatrixPhase { showingSequence, awaitingInput, roundFeedback, completed }

class _MemoryMatrixWidgetState extends State<MemoryMatrixWidget> {
  static const int _totalLevels = 5;

  late bool _reducedMotion;
  bool _motionInitialized = false;
  bool _isPaused = false;

  int _level = 1;
  int _elapsedSeconds = 0;
  int _attempts = 0;
  int _correctTaps = 0;

  List<int> _sequence = [];
  List<int> _userSequence = [];
  int? _activeHighlightedTile;
  String _statusText = 'Watch the illuminated pattern...';
  _MatrixPhase _phase = _MatrixPhase.showingSequence;

  Timer? _clockTimer;
  Timer? _stepTimer;
  final Random _rng = Random();

  int get _gridDim => switch (widget.difficulty) {
        GameDifficulty.gentle => 3,
        GameDifficulty.balanced => 4,
        GameDifficulty.deepFocus => 4,
      };

  int get _startingLength => switch (widget.difficulty) {
        GameDifficulty.gentle => 3,
        GameDifficulty.balanced => 4,
        GameDifficulty.deepFocus => 5,
      };

  int get _stepDurationMs => switch (widget.difficulty) {
        GameDifficulty.gentle => 650,
        GameDifficulty.balanced => 520,
        GameDifficulty.deepFocus => 420,
      };

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isPaused && _phase != _MatrixPhase.completed && mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
    _prepareLevel(1);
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
    _stepTimer?.cancel();
    super.dispose();
  }

  void _restartGame() {
    _stepTimer?.cancel();
    setState(() {
      _level = 1;
      _elapsedSeconds = 0;
      _attempts = 0;
      _correctTaps = 0;
      _isPaused = false;
    });
    _prepareLevel(1);
  }

  void _prepareLevel(int level) {
    _stepTimer?.cancel();
    final tileCount = _gridDim * _gridDim;
    final seqLen = (_startingLength + level - 1).clamp(3, 9);
    final chosen = <int>[];
    while (chosen.length < seqLen) {
      final candidate = _rng.nextInt(tileCount);
      if (chosen.isEmpty || chosen.last != candidate) {
        chosen.add(candidate);
      }
    }

    setState(() {
      _level = level;
      _sequence = chosen;
      _userSequence = [];
      _activeHighlightedTile = null;
      _phase = _MatrixPhase.showingSequence;
      _statusText = 'Level $level/$_totalLevels • Watch $seqLen illuminated tiles';
    });

    _playSequenceAnimation();
  }

  void _playSequenceAnimation() {
    _stepTimer?.cancel();
    int stepIndex = 0;

    void showNext() {
      if (!mounted || _phase != _MatrixPhase.showingSequence) return;
      if (_isPaused) {
        _stepTimer = Timer(const Duration(milliseconds: 250), showNext);
        return;
      }

      if (stepIndex >= _sequence.length) {
        setState(() {
          _activeHighlightedTile = null;
          _phase = _MatrixPhase.awaitingInput;
          _statusText =
              'Your turn: reproduce all ${_sequence.length} tiles in order';
        });
        return;
      }

      setState(() {
        _activeHighlightedTile = _sequence[stepIndex];
      });

      _stepTimer = Timer(
        Duration(milliseconds: _stepDurationMs),
        () {
          if (!mounted) return;
          setState(() => _activeHighlightedTile = null);
          stepIndex++;
          _stepTimer = Timer(
            Duration(milliseconds: _reducedMotion ? 120 : 180),
            showNext,
          );
        },
      );
    }

    _stepTimer = Timer(const Duration(milliseconds: 350), showNext);
  }

  void _handleTileTap(int index) {
    if (_isPaused || _phase != _MatrixPhase.awaitingInput) return;

    final nextPos = _userSequence.length;
    if (nextPos >= _sequence.length) return;

    final expectedTile = _sequence[nextPos];
    setState(() => _attempts++);

    if (index == expectedTile) {
      final updatedUserSeq = [..._userSequence, index];
      setState(() {
        _correctTaps++;
        _userSequence = updatedUserSeq;
      });

      if (updatedUserSeq.length == _sequence.length) {
        if (_level >= _totalLevels) {
          _stepTimer?.cancel();
          setState(() {
            _phase = _MatrixPhase.completed;
            _statusText = 'All $_totalLevels Memory Matrix sequences reproduced!';
          });
        } else {
          setState(() {
            _phase = _MatrixPhase.roundFeedback;
            _statusText = 'Sequence matched! Advancing to Level ${_level + 1}...';
          });
          _stepTimer = Timer(const Duration(milliseconds: 700), () {
            if (mounted) _prepareLevel(_level + 1);
          });
        }
      }
    } else {
      // Gentle non-punitive feedback: replay current level sequence calmly
      setState(() {
        _userSequence = [];
        _phase = _MatrixPhase.showingSequence;
        _statusText =
            'Gentle reset — watch Level $_level sequence once more ($nextPos/${_sequence.length})';
      });
      _playSequenceAnimation();
    }
  }

  int _computeAccuracy() {
    if (_attempts == 0) return 100;
    return ((_correctTaps / _attempts) * 100).round().clamp(0, 100);
  }

  GameResultMetrics _buildMetrics() {
    final acc = _computeAccuracy();
    final speedBonus = max(0, 15 - (_elapsedSeconds ~/ 15));
    final rawScore =
        ((acc * 0.85) + speedBonus).round().clamp(45, 100);
    return GameResultMetrics(
      score: rawScore,
      maxScore: 100,
      difficulty: widget.difficulty,
      levelReached: _level,
      highlightLabel: '$acc% accuracy • $_attempts taps',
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
    final tileCount = _gridDim * _gridDim;
    final accuracy = _computeAccuracy();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessGameHeader(
          modeLabel: 'Memory Matrix',
          elapsedSeconds: _elapsedSeconds,
          score: accuracy,
          progressText: 'Level $_level/$_totalLevels',
          difficulty: widget.difficulty,
          onStepOut: () {
            _stepTimer?.cancel();
            _submitCompletion();
          },
        ),
        const SizedBox(height: 10),
        WellnessGameControlsBar(
          isPaused: _isPaused,
          reducedMotion: _reducedMotion,
          personalBestScore: widget.personalBestScore,
          onTogglePause: _phase == _MatrixPhase.completed
              ? null
              : () => setState(() => _isPaused = !_isPaused),
          onRestart: _restartGame,
          onToggleReducedMotion: () =>
              setState(() => _reducedMotion = !_reducedMotion),
        ),
        const SizedBox(height: 12),
        if (_phase == _MatrixPhase.completed) ...[
          GameCompletionBanner(
            metrics: _buildMetrics(),
            elapsedSeconds: _elapsedSeconds,
            onReplay: _restartGame,
            onClaimAndFinish: _submitCompletion,
          ),
        ] else if (_isPaused) ...[
          GamePausedNoticeCard(
            onResume: () => setState(() => _isPaused = false),
          ),
        ] else ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: _phase == _MatrixPhase.showingSequence
                  ? AppColors.primary.withOpacity(0.11)
                  : const Color(0xFF10B981).withOpacity(0.11),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _statusText,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '${_userSequence.length}/${_sequence.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: tileCount,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _gridDim,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemBuilder: (context, index) {
                  final isIlluminated = _activeHighlightedTile == index;
                  final stepInUser = _userSequence.indexOf(index);
                  final isUserSelected = stepInUser != -1;
                  final isActive = isIlluminated || isUserSelected;

                  return GestureDetector(
                    key: Key('matrix_tile_$index'),
                    onTap: () => _handleTileTap(index),
                    child: AnimatedContainer(
                      duration: Duration(
                        milliseconds: _reducedMotion ? 0 : 180,
                      ),
                      decoration: BoxDecoration(
                        color: isIlluminated
                            ? AppColors.primary
                            : isUserSelected
                                ? const Color(0xFF10B981)
                                : (isDark
                                    ? AppColors.darkSurface
                                    : const Color(0xFFF3F4F6)),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isActive
                              ? Colors.white.withOpacity(0.7)
                              : (isDark
                                  ? AppColors.darkDivider
                                  : const Color(0xFFD1D5DB)),
                          width: isActive ? 2 : 1,
                        ),
                        boxShadow: isIlluminated && !_reducedMotion
                            ? [
                                BoxShadow(
                                  color: AppColors.primary.withOpacity(0.45),
                                  blurRadius: 12,
                                ),
                              ]
                            : const [],
                      ),
                      child: Center(
                        child: isIlluminated
                            ? const Icon(Icons.auto_awesome_rounded,
                                color: Colors.white, size: 22)
                            : isUserSelected
                                ? Text(
                                    '${stepInUser + 1}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                    ),
                                  )
                                : null,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          if (_phase == _MatrixPhase.awaitingInput) ...[
            const SizedBox(height: 10),
            Center(
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _userSequence = [];
                    _phase = _MatrixPhase.showingSequence;
                    _statusText = 'Replaying Level $_level sequence...';
                  });
                  _playSequenceAnimation();
                },
                icon: const Icon(Icons.visibility_outlined, size: 17),
                label: const Text('Show Pattern Again'),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
