import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../../../services/media/ambient_audio_service.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

enum _FlowPhase { inhale, hold, exhale, rest }

class CalmFlowWidget extends StatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final Function(int elapsedSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final GameDifficulty difficulty;
  final int sessionsCompleted;

  const CalmFlowWidget({
    super.key,
    required this.onFinish,
    this.onCompleteWithMetrics,
    this.difficulty = GameDifficulty.gentle,
    this.sessionsCompleted = 0,
  });

  @override
  State<CalmFlowWidget> createState() => _CalmFlowWidgetState();
}

class _CalmFlowWidgetState extends State<CalmFlowWidget>
    with SingleTickerProviderStateMixin {
  int _selectedDurationMinutes = 3;
  String _cadenceStyle = 'coherent'; // 'coherent', 'box', '478'
  AmbientSoundMode _soundMode = AmbientSoundMode.off;

  bool _isPaused = false;
  bool _isCompleted = false;
  late bool _reducedMotion;
  bool _motionInitialized = false;

  int _elapsedSeconds = 0;
  int _cyclesCompleted = 0;
  _FlowPhase _phase = _FlowPhase.inhale;
  int _phaseRemaining = 5;

  Timer? _tickTimer;
  late AnimationController _breathController;

  int get _targetSeconds => _selectedDurationMinutes * 60;

  @override
  void initState() {
    super.initState();
    _selectedDurationMinutes = switch (widget.difficulty) {
      GameDifficulty.gentle => 1,
      GameDifficulty.balanced => 3,
      GameDifficulty.deepFocus => 5,
    };
    _cadenceStyle = switch (widget.difficulty) {
      GameDifficulty.gentle => 'coherent',
      GameDifficulty.balanced => 'box',
      GameDifficulty.deepFocus => '478',
    };
    _breathController = AnimationController(
      vsync: this,
      duration: Duration(seconds: _durationForPhase(_FlowPhase.inhale)),
    );
    _beginPhase(_FlowPhase.inhale);
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) => _onSecond());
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
    _tickTimer?.cancel();
    _breathController.dispose();
    AmbientAudioService.bridge.stop();
    super.dispose();
  }

  int _durationForPhase(_FlowPhase p) {
    if (_cadenceStyle == 'coherent') {
      return (p == _FlowPhase.inhale || p == _FlowPhase.exhale) ? 5 : 0;
    }
    if (_cadenceStyle == 'box') {
      return 4;
    }
    // 4-7-8 calm breathing
    switch (p) {
      case _FlowPhase.inhale:
        return 4;
      case _FlowPhase.hold:
        return 7;
      case _FlowPhase.exhale:
        return 8;
      case _FlowPhase.rest:
        return 0;
    }
  }

  _FlowPhase _nextPhase(_FlowPhase current) {
    const order = _FlowPhase.values;
    var nextIdx = (order.indexOf(current) + 1) % order.length;
    while (_durationForPhase(order[nextIdx]) == 0) {
      nextIdx = (nextIdx + 1) % order.length;
    }
    if (order[nextIdx] == _FlowPhase.inhale) {
      _cyclesCompleted++;
    }
    return order[nextIdx];
  }

  void _beginPhase(_FlowPhase p) {
    final secs = _durationForPhase(p).clamp(1, 10);
    _phase = p;
    _phaseRemaining = secs;

    if (!_motionInitialized || !_reducedMotion) {
      _breathController.duration = Duration(seconds: secs);
      if (p == _FlowPhase.inhale) {
        _breathController.forward(from: 0);
      } else if (p == _FlowPhase.exhale) {
        _breathController.reverse(from: 1);
      }
    }
  }

  void _onSecond() {
    if (!mounted || _isPaused || _isCompleted) return;

    setState(() {
      _elapsedSeconds++;
      _phaseRemaining--;
      if (_phaseRemaining <= 0) {
        _beginPhase(_nextPhase(_phase));
      }
      if (_elapsedSeconds >= _targetSeconds) {
        _isCompleted = true;
        AmbientAudioService.bridge.stop();
      }
    });
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
      if (_isPaused) {
        _breathController.stop();
      } else if (!_reducedMotion) {
        if (_phase == _FlowPhase.inhale) {
          _breathController.forward();
        } else if (_phase == _FlowPhase.exhale) {
          _breathController.reverse();
        }
      }
    });
    AmbientAudioService.bridge.setPaused(_isPaused);
  }

  void _restart() {
    setState(() {
      _elapsedSeconds = 0;
      _cyclesCompleted = 0;
      _isPaused = false;
      _isCompleted = false;
      _beginPhase(_FlowPhase.inhale);
    });
    if (_soundMode != AmbientSoundMode.off) {
      AmbientAudioService.bridge.start(_soundMode);
    }
  }

  Future<void> _setAmbient(AmbientSoundMode mode) async {
    setState(() => _soundMode = mode);
    if (mode == AmbientSoundMode.off) {
      await AmbientAudioService.bridge.stop();
    } else {
      await AmbientAudioService.bridge.start(mode);
      if (_isPaused) {
        await AmbientAudioService.bridge.setPaused(true);
      }
    }
  }

  String _phaseLabel(_FlowPhase p) {
    switch (p) {
      case _FlowPhase.inhale:
        return 'Breathe In Gently';
      case _FlowPhase.hold:
        return 'Hold Softly';
      case _FlowPhase.exhale:
        return 'Slow Exhale';
      case _FlowPhase.rest:
        return 'Rest & Settle';
    }
  }

  GameResultMetrics _buildMetrics() {
    return GameResultMetrics(
      score: 100,
      maxScore: 100,
      difficulty: widget.difficulty,
      levelReached: _selectedDurationMinutes,
      highlightLabel: '$_cyclesCompleted breath cycles • ${_elapsedSeconds}s calm',
    );
  }

  void _submitCompletion() {
    AmbientAudioService.bridge.stop();
    final m = _buildMetrics();
    if (widget.onCompleteWithMetrics != null) {
      widget.onCompleteWithMetrics!(_elapsedSeconds.clamp(1, 3600), m);
    } else {
      widget.onFinish(_elapsedSeconds.clamp(1, 3600));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progressRatio = (_elapsedSeconds / _targetSeconds).clamp(0.0, 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessGameHeader(
          modeLabel: 'Calm Flow',
          elapsedSeconds: _elapsedSeconds,
          progressText: '$_cyclesCompleted cycles',
          difficulty: widget.difficulty,
          onStepOut: _submitCompletion,
        ),
        const SizedBox(height: 10),
        WellnessGameControlsBar(
          isPaused: _isPaused,
          reducedMotion: _reducedMotion,
          onTogglePause: _isCompleted ? null : _togglePause,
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
          GamePausedNoticeCard(onResume: _togglePause),
        ] else ...[
          // Duration & Sound Options
          Row(
            children: [
              const Text('Duration:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [1, 3, 5, 8].map((mins) {
                      final selected = _selectedDurationMinutes == mins;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('${mins}m'),
                          selected: selected,
                          onSelected: (_) => setState(() {
                            _selectedDurationMinutes = mins;
                          }),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Text('Ambient:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: AmbientSoundMode.values.map((mode) {
                      final selected = _soundMode == mode;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: Key('calm_sound_${mode.name}'),
                          label: Text(mode.label),
                          selected: selected,
                          onSelected: (_) => _setAmbient(mode),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: AnimatedBuilder(
              animation: _breathController,
              builder: (_, __) {
                final t = _reducedMotion ? 0.55 : _breathController.value;
                final size = 115.0 + (75.0 * t);
                return SizedBox(
                  height: 205,
                  width: 205,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 196,
                        height: 196,
                        child: CircularProgressIndicator(
                          value: progressRatio,
                          strokeWidth: 4,
                          backgroundColor: isDark
                              ? AppColors.darkDivider
                              : const Color(0xFFE5E7EB),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.primary),
                        ),
                      ),
                      Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppColors.secondary.withOpacity(0.42),
                              AppColors.primary.withOpacity(0.18),
                            ],
                          ),
                          border: Border.all(
                            color: AppColors.primary.withOpacity(0.55),
                            width: 2,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$_phaseRemaining',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.primaryDark,
                            ),
                          ),
                          Text(
                            _phaseLabel(_phase),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Completed calm sessions saved: ${widget.sessionsCompleted} • Zero pressure — step out anytime.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('calm_flow_finish_btn'),
              onPressed: _submitCompletion,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: const Text(
                'Complete Calm Session',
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
