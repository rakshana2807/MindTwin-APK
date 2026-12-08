import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

class _MatrixGlyph {
  final int shapeIndex; // 0: circle, 1: square, 2: diamond, 3: triangle
  final int colorIndex; // 0: indigo, 1: emerald, 2: coral, 3: amber
  final int count; // 1..3

  const _MatrixGlyph({
    required this.shapeIndex,
    required this.colorIndex,
    required this.count,
  });

  @override
  bool operator ==(Object other) =>
      other is _MatrixGlyph &&
      other.shapeIndex == shapeIndex &&
      other.colorIndex == colorIndex &&
      other.count == count;

  @override
  int get hashCode => Object.hash(shapeIndex, colorIndex, count);
}

class _ArchitectPuzzle {
  final String title;
  final String hint;
  final List<_MatrixGlyph> cells; // 8 known cells of 3x3 (last is answer)
  final _MatrixGlyph answer;
  final List<_MatrixGlyph> options;

  const _ArchitectPuzzle({
    required this.title,
    required this.hint,
    required this.cells,
    required this.answer,
    required this.options,
  });
}

class PatternArchitectWidget extends StatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final Function(int elapsedSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final GameDifficulty difficulty;
  final int personalBestScore;

  const PatternArchitectWidget({
    super.key,
    required this.onFinish,
    this.onCompleteWithMetrics,
    this.difficulty = GameDifficulty.gentle,
    this.personalBestScore = 0,
  });

  @override
  State<PatternArchitectWidget> createState() => _PatternArchitectWidgetState();
}

class _PatternArchitectWidgetState extends State<PatternArchitectWidget> {
  static const List<Color> _palette = [
    Color(0xFF8B7CF6),
    Color(0xFF10B981),
    Color(0xFFF97316),
    Color(0xFFF59E0B),
  ];

  late List<_ArchitectPuzzle> _puzzles;
  int _puzzleIndex = 0;
  int _correctFirstTry = 0;
  int _totalAnswers = 0;
  bool _hadWrongOnCurrent = false;
  bool _showHint = false;
  bool _isPaused = false;
  bool _isCompleted = false;
  late bool _reducedMotion;
  bool _motionInitialized = false;
  String? _feedbackBanner;
  int _elapsedSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _puzzles = _buildPuzzles(widget.difficulty);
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

  List<_ArchitectPuzzle> _buildPuzzles(GameDifficulty diff) {
    final rng = Random(diff.index + 17);
    final total = diff == GameDifficulty.gentle ? 4 : (diff == GameDifficulty.balanced ? 5 : 6);
    final puzzles = <_ArchitectPuzzle>[];

    for (var lvl = 0; lvl < total; lvl++) {
      final shapeOffset = (lvl + rng.nextInt(4)) % 4;
      final colorOffset = (lvl * 2 + rng.nextInt(4)) % 4;

      final grid = <_MatrixGlyph>[];
      for (var r = 0; r < 3; r++) {
        for (var c = 0; c < 3; c++) {
          final int shape;
          final int color;
          final int count;
          if (diff == GameDifficulty.gentle) {
            // Single primary rule across columns/rows
            shape = (r + shapeOffset) % 4;
            color = (c + colorOffset) % 3;
            count = 1;
          } else if (diff == GameDifficulty.balanced) {
            shape = (r + c + shapeOffset) % 4;
            color = (r + colorOffset) % 4;
            count = (c % 2) + 1;
          } else {
            shape = (r + c + shapeOffset) % 4;
            color = ((r * 2) + c + colorOffset) % 4;
            count = ((r + c) % 3) + 1;
          }
          grid.add(_MatrixGlyph(shapeIndex: shape, colorIndex: color, count: count));
        }
      }

      final answer = grid.last;
      final known = grid.sublist(0, 8);

      final distractors = <_MatrixGlyph>{answer};
      var guard = 0;
      while (distractors.length < 4 && guard < 40) {
        guard++;
        final alt = _MatrixGlyph(
          shapeIndex: (answer.shapeIndex + rng.nextInt(3) + (guard % 2)) % 4,
          colorIndex: (answer.colorIndex + rng.nextInt(3) + ((guard + 1) % 2)) % 4,
          count: diff == GameDifficulty.gentle
              ? 1
              : ((answer.count + (guard % 2)) % 3) + 1,
        );
        distractors.add(alt);
      }
      final optionList = distractors.toList()..shuffle(rng);

      puzzles.add(
        _ArchitectPuzzle(
          title: 'Matrix ${lvl + 1} of $total',
          hint: diff == GameDifficulty.gentle
              ? 'Each row shares one shape while color shifts left to right.'
              : diff == GameDifficulty.balanced
                  ? 'Watch how both shape and symbol count shift diagonally.'
                  : 'Track shape, tint, and symbol count progression simultaneously.',
          cells: known,
          answer: answer,
          options: optionList,
        ),
      );
    }
    return puzzles;
  }

  void _restart() {
    setState(() {
      _puzzles = _buildPuzzles(widget.difficulty);
      _puzzleIndex = 0;
      _correctFirstTry = 0;
      _totalAnswers = 0;
      _hadWrongOnCurrent = false;
      _showHint = false;
      _isPaused = false;
      _isCompleted = false;
      _feedbackBanner = null;
      _elapsedSeconds = 0;
    });
  }

  void _selectOption(_MatrixGlyph chosen) {
    if (_isPaused || _isCompleted) return;
    final current = _puzzles[_puzzleIndex];
    setState(() => _totalAnswers++);

    if (chosen == current.answer) {
      if (!_hadWrongOnCurrent) {
        _correctFirstTry++;
      }
      if (_puzzleIndex + 1 >= _puzzles.length) {
        setState(() {
          _isCompleted = true;
          _feedbackBanner = null;
        });
      } else {
        setState(() {
          _puzzleIndex++;
          _hadWrongOnCurrent = false;
          _showHint = false;
          _feedbackBanner = 'Clean match! Moving to Matrix ${_puzzleIndex + 1}.';
        });
      }
    } else {
      setState(() {
        _hadWrongOnCurrent = true;
        _feedbackBanner = 'Not quite — compare rows and columns carefully.';
      });
    }
  }

  GameResultMetrics _buildMetrics() {
    final acc = _totalAnswers > 0
        ? ((_correctFirstTry / _puzzles.length) * 100).round().clamp(35, 100)
        : 100;
    final timeBonus = max(0, 10 - (_elapsedSeconds ~/ 20));
    final score = ((acc * 0.9) + timeBonus).round().clamp(40, 100);
    return GameResultMetrics(
      score: score,
      maxScore: 100,
      difficulty: widget.difficulty,
      levelReached: _puzzleIndex + 1,
      highlightLabel: '$_correctFirstTry/${_puzzles.length} solved cleanly',
    );
  }

  void _submitCompletion() {
    final metrics = _buildMetrics();
    if (widget.onCompleteWithMetrics != null) {
      widget.onCompleteWithMetrics!(_elapsedSeconds, metrics);
    } else {
      widget.onFinish(_elapsedSeconds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final puzzle = _puzzles[_puzzleIndex];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessGameHeader(
          modeLabel: 'Pattern Architect',
          elapsedSeconds: _elapsedSeconds,
          score: _correctFirstTry * 20,
          progressText: 'Puzzle ${_puzzleIndex + 1}/${_puzzles.length}',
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
          Text(
            'Complete the 3x3 Visual Matrix',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 250),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 9,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemBuilder: (context, idx) {
                  final isMissing = idx == 8;
                  return Container(
                    decoration: BoxDecoration(
                      color: isMissing
                          ? AppColors.primary.withOpacity(0.12)
                          : (isDark
                              ? AppColors.darkSurface
                              : const Color(0xFFF9FAFB)),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isMissing
                            ? AppColors.primary
                            : (isDark
                                ? AppColors.darkDivider
                                : const Color(0xFFE5E7EB)),
                        width: isMissing ? 1.8 : 1,
                      ),
                    ),
                    child: Center(
                      child: isMissing
                          ? const Text(
                              '?',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            )
                          : _buildGlyphWidget(puzzle.cells[idx]),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_feedbackBanner != null) ...[
            Text(
              _feedbackBanner!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _hadWrongOnCurrent
                    ? AppColors.warningOrange
                    : const Color(0xFF059669),
              ),
            ),
            const SizedBox(height: 6),
          ],
          if (_showHint)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                puzzle.hint,
                textAlign: TextAlign.center,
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
                label: const Text('Need a Hint?'),
              ),
            ),
          const Text(
            'Select the missing tile:',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(puzzle.options.length, (i) {
              final opt = puzzle.options[i];
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    key: Key('architect_option_$i'),
                    onTap: () => _selectOption(opt),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkDivider
                              : const Color(0xFFD1D5DB),
                        ),
                      ),
                      child: Center(child: _buildGlyphWidget(opt)),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }

  Widget _buildGlyphWidget(_MatrixGlyph g) {
    final color = _palette[g.colorIndex % _palette.length];
    final IconData icon = switch (g.shapeIndex) {
      0 => Icons.circle_rounded,
      1 => Icons.square_rounded,
      2 => Icons.diamond_rounded,
      _ => Icons.change_history_rounded,
    };

    return Wrap(
      spacing: 2,
      runSpacing: 2,
      alignment: WrapAlignment.center,
      children: List.generate(
        g.count,
        (_) => Icon(icon, size: g.count > 2 ? 15 : 20, color: color),
      ),
    );
  }
}
