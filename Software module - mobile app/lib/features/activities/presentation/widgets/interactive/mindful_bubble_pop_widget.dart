import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

class MindfulBubblePopWidget extends StatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final Function(int elapsedSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final GameDifficulty difficulty;

  const MindfulBubblePopWidget({
    super.key,
    required this.onFinish,
    this.onCompleteWithMetrics,
    this.difficulty = GameDifficulty.gentle,
  });

  @override
  State<MindfulBubblePopWidget> createState() => _MindfulBubblePopWidgetState();
}

class _BubbleItem {
  final int id;
  double x;
  double y;
  final double baseX;
  final double speed;
  final double size;
  final double phase;
  final Color color;
  final bool isLotusBonus;
  bool isPopping;

  _BubbleItem({
    required this.id,
    required this.baseX,
    required this.y,
    required this.speed,
    required this.size,
    required this.phase,
    required this.color,
    this.isLotusBonus = false,
  })  : x = baseX,
        isPopping = false;
}

class _RippleEffect {
  final double x;
  final double y;
  final Color color;
  final String label;
  double progress = 0.0;

  _RippleEffect(this.x, this.y, this.color, this.label);
}

class _MindfulBubblePopWidgetState extends State<MindfulBubblePopWidget> {
  final List<_BubbleItem> _bubbles = [];
  final List<_RippleEffect> _ripples = [];
  int _poppedCount = 0;
  int _calmScore = 0;
  int _elapsedSeconds = 0;
  int _nextId = 1;
  bool _isPaused = false;
  bool _goalReached = false;

  Timer? _sessionTimer;
  Timer? _spawnerTimer;
  Timer? _physicsTimer;

  static const List<Color> _bubbleColors = [
    Color(0xFFC084FC),
    Color(0xFF93C5FD),
    Color(0xFFA7F3D0),
    Color(0xFFFDA4AF),
    Color(0xFFFDE047),
  ];

  static const List<String> _calmWords = [
    'Calm',
    'Ease',
    'Release',
    'Breathe',
    'Soften',
  ];

  int get _targetPops => switch (widget.difficulty) {
        GameDifficulty.gentle => 12,
        GameDifficulty.balanced => 18,
        GameDifficulty.deepFocus => 24,
      };

  @override
  void initState() {
    super.initState();
    _startTimers();
  }

  void _startTimers() {
    _sessionTimer?.cancel();
    _spawnerTimer?.cancel();
    _physicsTimer?.cancel();

    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_goalReached && !_isPaused) {
        setState(() => _elapsedSeconds++);
      }
    });

    final spawnMs = widget.difficulty == GameDifficulty.deepFocus ? 680 : 880;
    _spawnerTimer =
        Timer.periodic(Duration(milliseconds: spawnMs), (_) {
      if (!mounted || _goalReached || _isPaused || _bubbles.length >= 13) {
        return;
      }
      final random = Random();
      final speedScale = switch (widget.difficulty) {
        GameDifficulty.gentle => 1.0,
        GameDifficulty.balanced => 1.35,
        GameDifficulty.deepFocus => 1.65,
      };
      final sizeScale = widget.difficulty == GameDifficulty.deepFocus ? 46.0 : 54.0;
      final bonus = random.nextInt(5) == 0;
      setState(() {
        _bubbles.add(
          _BubbleItem(
            id: _nextId++,
            baseX: 0.10 + random.nextDouble() * 0.72,
            y: 330.0,
            speed: (1.1 + random.nextDouble() * 1.2) * speedScale,
            size: sizeScale + random.nextDouble() * 20.0,
            phase: random.nextDouble() * 2 * pi,
            color: _bubbleColors[random.nextInt(_bubbleColors.length)],
            isLotusBonus: bonus,
          ),
        );
      });
    });

    _physicsTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!mounted || _isPaused || _goalReached) return;
      setState(() {
        for (final b in _bubbles) {
          b.y -= b.speed;
          b.x = (b.baseX + sin(b.y * 0.025 + b.phase) * 0.06)
              .clamp(0.06, 0.84);
        }
        _bubbles.removeWhere((b) => b.y < -80 && !b.isPopping);

        for (final r in _ripples) {
          r.progress += 0.06;
        }
        _ripples.removeWhere((r) => r.progress >= 1.0);
      });
    });
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _spawnerTimer?.cancel();
    _physicsTimer?.cancel();
    super.dispose();
  }

  void _popBubble(_BubbleItem item, double containerWidth) {
    if (item.isPopping || _goalReached || _isPaused) return;
    setState(() {
      _poppedCount++;
      _calmScore += item.isLotusBonus ? 10 : 5;
      item.isPopping = true;
      _ripples.add(_RippleEffect(
        item.x * containerWidth + item.size * 0.5,
        item.y + item.size * 0.5,
        item.color,
        item.isLotusBonus
            ? '+Grace'
            : _calmWords[_poppedCount % _calmWords.length],
      ));
      if (_poppedCount >= _targetPops) {
        _goalReached = true;
      }
    });

    Future.delayed(const Duration(milliseconds: 180), () {
      if (mounted) {
        setState(() => _bubbles.removeWhere((b) => b.id == item.id));
      }
    });
  }

  void _replay() {
    setState(() {
      _bubbles.clear();
      _ripples.clear();
      _poppedCount = 0;
      _calmScore = 0;
      _elapsedSeconds = 0;
      _isPaused = false;
      _goalReached = false;
    });
  }

  void _finishSession() {
    final secs = max(_elapsedSeconds, 15);
    final metrics = GameResultMetrics(
      score: min(100, max(50, ((_poppedCount / _targetPops) * 100).round())),
      maxScore: 100,
      difficulty: widget.difficulty,
      levelReached: _poppedCount,
      highlightLabel: '$_poppedCount Bubbles Released • $_calmScore Calm Pts',
    );
    if (widget.onCompleteWithMetrics != null) {
      widget.onCompleteWithMetrics!(secs, metrics);
    } else {
      widget.onFinish(secs);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WellnessGameHeader(
          modeLabel: 'Zen Ripple Pop',
          elapsedSeconds: _elapsedSeconds,
          score: _calmScore,
          progressText: '$_poppedCount/$_targetPops Pops',
          difficulty: widget.difficulty,
          onStepOut: _finishSession,
        ),
        const SizedBox(height: 12),
        if (_goalReached) ...[
          GameCompletionBanner(
            metrics: GameResultMetrics(
              score: 100,
              maxScore: 100,
              difficulty: widget.difficulty,
              levelReached: _poppedCount,
              highlightLabel: '$_poppedCount Gentle Pops • Calm Flow',
            ),
            elapsedSeconds: max(_elapsedSeconds, 15),
            onReplay: _replay,
            onClaimAndFinish: _finishSession,
          ),
        ] else ...[
          Container(
            height: 310,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFEAF2FC),
                  Color(0xFFDBEAFE),
                  Color(0xFFF0FDF4),
                ],
              ),
              border: Border.all(color: AppColors.divider),
            ),
            child: RepaintBoundary(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  return Stack(
                    children: [
                      // Expanding concentric ripple rings
                      for (final r in _ripples)
                        Positioned(
                          left: r.x - 28 * r.progress,
                          top: r.y - 28 * r.progress,
                          child: Opacity(
                            opacity: (1.0 - r.progress).clamp(0.0, 1.0),
                            child: Column(
                              children: [
                                Text(
                                  r.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: r.color.withOpacity(0.95),
                                  ),
                                ),
                                Container(
                                  width: 56 * r.progress,
                                  height: 56 * r.progress,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: r.color,
                                      width: 2.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      // Floating translucent iridescent bubbles
                      for (final bubble in _bubbles)
                        Positioned(
                          left: bubble.x * w,
                          top: bubble.y,
                          child: GestureDetector(
                            onTap: () => _popBubble(bubble, w),
                            child: AnimatedScale(
                              scale: bubble.isPopping ? 1.35 : 1.0,
                              duration: const Duration(milliseconds: 140),
                              child: Container(
                                width: bubble.size,
                                height: bubble.size,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      Colors.white.withOpacity(0.95),
                                      bubble.color.withOpacity(0.55),
                                      bubble.color.withOpacity(0.22),
                                    ],
                                    center: const Alignment(-0.35, -0.35),
                                  ),
                                  border: Border.all(
                                    color: bubble.isLotusBonus
                                        ? const Color(0xFFF59E0B)
                                        : Colors.white.withOpacity(0.6),
                                    width: bubble.isLotusBonus ? 2.0 : 1.0,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: bubble.color.withOpacity(0.32),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Text(
                                    bubble.isLotusBonus ? '🪷' : '✨',
                                    style:
                                        TextStyle(fontSize: bubble.size * 0.36),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (_isPaused)
                        Container(
                          color: Colors.white.withValues(alpha: 0.72),
                          alignment: Alignment.center,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: AppColors.softShadow,
                            ),
                            child: const Text(
                              'Paused • Resume whenever ready',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          ResponsiveActionButtons(
            actions: [
              ResponsiveActionButtonSpec(
                label: _isPaused ? 'Resume' : 'Pause',
                icon: _isPaused
                    ? Icons.play_arrow_rounded
                    : Icons.pause_rounded,
                onPressed: () => setState(() => _isPaused = !_isPaused),
                variant: ResponsiveButtonVariant.outlined,
              ),
              ResponsiveActionButtonSpec(
                label: 'Restart',
                icon: Icons.refresh_rounded,
                onPressed: _replay,
                variant: ResponsiveButtonVariant.outlined,
              ),
              ResponsiveActionButtonSpec(
                label: 'Complete Session',
                icon: Icons.check_circle_outline_rounded,
                onPressed: _finishSession,
                variant: ResponsiveButtonVariant.primary,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
