import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

class MemoryMatchWidget extends StatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final Function(int elapsedSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final GameDifficulty difficulty;

  const MemoryMatchWidget({
    super.key,
    required this.onFinish,
    this.onCompleteWithMetrics,
    this.difficulty = GameDifficulty.gentle,
  });

  @override
  State<MemoryMatchWidget> createState() => _MemoryMatchWidgetState();
}

class _CardModel {
  final int id;
  final String symbol;
  final String name;
  final Color tint;
  bool isFlipped;
  bool isMatched;

  _CardModel({
    required this.id,
    required this.symbol,
    required this.name,
    required this.tint,
  })  : isFlipped = false,
        isMatched = false;
}

class _MemoryMatchWidgetState extends State<MemoryMatchWidget> {
  static const List<Map<String, dynamic>> _symbols = [
    {'symbol': '🌿', 'name': 'Sage Leaf', 'color': Color(0xFF10B981)},
    {'symbol': '🌸', 'name': 'Lotus', 'color': Color(0xFFEC4899)},
    {'symbol': '🌊', 'name': 'Ocean Wave', 'color': Color(0xFF38BDF8)},
    {'symbol': '🐚', 'name': 'Shell', 'color': Color(0xFFF59E0B)},
    {'symbol': '☀️', 'name': 'Sunbeam', 'color': Color(0xFFFACC15)},
    {'symbol': '💜', 'name': 'Calm Heart', 'color': Color(0xFF8B7CF6)},
    {'symbol': '🦋', 'name': 'Butterfly', 'color': Color(0xFF6366F1)},
    {'symbol': '🌙', 'name': 'Crescent', 'color': Color(0xFF14B8A6)},
  ];

  late List<_CardModel> _cards;
  final List<int> _flippedIndices = [];
  int _moves = 0;
  int _matchedPairs = 0;
  bool _isProcessing = false;
  bool _isCompleted = false;
  int _elapsedSeconds = 0;
  Timer? _timer;

  int get _pairCount => switch (widget.difficulty) {
        GameDifficulty.gentle => 4,
        GameDifficulty.balanced => 6,
        GameDifficulty.deepFocus => 8,
      };

  @override
  void initState() {
    super.initState();
    _setupDeck();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isCompleted && mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _setupDeck() {
    final list = <_CardModel>[];
    int idx = 0;
    for (int i = 0; i < _pairCount; i++) {
      final s = _symbols[i];
      list.add(_CardModel(
        id: idx++,
        symbol: s['symbol'] as String,
        name: s['name'] as String,
        tint: s['color'] as Color,
      ));
      list.add(_CardModel(
        id: idx++,
        symbol: s['symbol'] as String,
        name: s['name'] as String,
        tint: s['color'] as Color,
      ));
    }
    list.shuffle(Random());
    setState(() {
      _cards = list;
      _flippedIndices.clear();
      _moves = 0;
      _matchedPairs = 0;
      _elapsedSeconds = 0;
      _isProcessing = false;
      _isCompleted = false;
    });
  }

  int _computeScore() {
    final excessMoves = max(0, _moves - _pairCount);
    final penalty = excessMoves * 4;
    return max(65, 100 - penalty);
  }

  void _handleCardTap(int index) {
    if (_isProcessing ||
        _isCompleted ||
        _cards[index].isFlipped ||
        _cards[index].isMatched) {
      return;
    }

    setState(() {
      _cards[index].isFlipped = true;
      _flippedIndices.add(index);
    });

    if (_flippedIndices.length == 2) {
      _moves++;
      _isProcessing = true;
      final first = _flippedIndices[0];
      final second = _flippedIndices[1];

      if (_cards[first].symbol == _cards[second].symbol) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          setState(() {
            _cards[first].isMatched = true;
            _cards[second].isMatched = true;
            _matchedPairs++;
            _flippedIndices.clear();
            _isProcessing = false;
            if (_cards.every((c) => c.isMatched)) {
              _isCompleted = true;
            }
          });
        });
      } else {
        Future.delayed(const Duration(milliseconds: 800), () {
          if (!mounted) return;
          setState(() {
            _cards[first].isFlipped = false;
            _cards[second].isFlipped = false;
            _flippedIndices.clear();
            _isProcessing = false;
          });
        });
      }
    }
  }

  void _finishWithMetrics() {
    final secs = max(_elapsedSeconds, 15);
    final metrics = GameResultMetrics(
      score: _isCompleted ? _computeScore() : (_matchedPairs * 15).clamp(20, 80),
      maxScore: 100,
      difficulty: widget.difficulty,
      levelReached: _matchedPairs,
      highlightLabel: _isCompleted
          ? '$_moves Moves • Sharp Recall'
          : '$_matchedPairs/$_pairCount Pairs Matched',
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
    final currentScore = _isCompleted ? _computeScore() : _matchedPairs * 12;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WellnessGameHeader(
          modeLabel: 'Memory Match',
          elapsedSeconds: _elapsedSeconds,
          score: currentScore,
          progressText: '$_matchedPairs/$_pairCount Pairs • $_moves Moves',
          difficulty: widget.difficulty,
          onStepOut: _finishWithMetrics,
        ),
        const SizedBox(height: 14),
        if (_isCompleted) ...[
          GameCompletionBanner(
            metrics: GameResultMetrics(
              score: _computeScore(),
              maxScore: 100,
              difficulty: widget.difficulty,
              levelReached: _pairCount,
              highlightLabel: '$_moves Moves • Calm Recall',
            ),
            elapsedSeconds: max(_elapsedSeconds, 15),
            onReplay: _setupDeck,
            onClaimAndFinish: _finishWithMetrics,
          ),
          const SizedBox(height: 14),
        ],
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _cards.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 0.92,
          ),
          itemBuilder: (context, index) {
            final card = _cards[index];
            final showFace = card.isFlipped || card.isMatched;

            return GestureDetector(
              onTap: () => _handleCardTap(index),
              child: TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 320),
                tween: Tween<double>(begin: 0.0, end: showFace ? pi : 0.0),
                curve: Curves.easeOutBack,
                builder: (context, angle, _) {
                  final isFrontVisible = angle > (pi / 2);
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0015)
                      ..rotateY(angle),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: isFrontVisible
                            ? null
                            : const LinearGradient(
                                colors: [AppColors.primaryLight, AppColors.primary],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                        color: isFrontVisible
                            ? (isDark ? AppColors.darkSurface : Colors.white)
                            : null,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: card.isMatched
                              ? const Color(0xFF10B981)
                              : (isFrontVisible
                                  ? card.tint.withValues(alpha: 0.55)
                                  : AppColors.secondary),
                          width: card.isMatched ? 2.2 : 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: card.isMatched
                                ? const Color(0xFF10B981).withOpacity(0.22)
                                : Colors.black.withOpacity(0.06),
                            blurRadius: 7,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.rotationY(
                              isFrontVisible ? pi : 0.0),
                          child: isFrontVisible
                              ? Text(
                                  card.symbol,
                                  style: const TextStyle(fontSize: 26),
                                )
                              : const Icon(
                                  Icons.spa_rounded,
                                  color: Colors.white70,
                                  size: 20,
                                ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        if (!_isCompleted)
          ResponsiveActionButtons(
            stackPrimaryFirst: true,
            actions: [
              ResponsiveActionButtonSpec(
                label: 'Reset',
                icon: Icons.refresh_rounded,
                onPressed: _setupDeck,
                variant: ResponsiveButtonVariant.outlined,
              ),
              ResponsiveActionButtonSpec(
                label: 'Finish Anytime',
                icon: Icons.check_circle_outline_rounded,
                onPressed: _finishWithMetrics,
                variant: ResponsiveButtonVariant.primary,
              ),
            ],
          ),
      ],
    );
  }
}
