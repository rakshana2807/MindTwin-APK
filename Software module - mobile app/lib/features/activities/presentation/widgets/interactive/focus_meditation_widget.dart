import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../../../services/media/ambient_audio_service.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

enum FocusMeditationSection { meditation, focusReset }

enum MeditationSubMode { breathing, bodyRelaxation, mindfulness }

/// Combined Focus & Meditation interactive practice workspace.
/// Integrates calm Meditation guidance + practical Focus Reset routines as one activity.
class FocusAndMeditationWidget extends StatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final GameDifficulty difficulty;
  final Function(int durationSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final FocusMeditationSection initialSection;

  const FocusAndMeditationWidget({
    super.key,
    required this.onFinish,
    this.difficulty = GameDifficulty.gentle,
    this.onCompleteWithMetrics,
    this.initialSection = FocusMeditationSection.meditation,
  });

  @override
  State<FocusAndMeditationWidget> createState() =>
      _FocusAndMeditationWidgetState();
}

class _FocusAndMeditationWidgetState extends State<FocusAndMeditationWidget>
    with SingleTickerProviderStateMixin {
  late FocusMeditationSection _section;
  MeditationSubMode _meditationMode = MeditationSubMode.breathing;
  int _selectedMinutes = 3; // 2, 5, 10 (plus 3 default)
  AmbientSoundMode _soundMode = AmbientSoundMode.off;

  bool _isPaused = false;
  bool _timerCompleted = false;
  int _elapsedSeconds = 0;

  // Meditation guidance
  late AnimationController _pulseController;
  int _breathSecond = 0; // 4s inhale, 4s hold, 6s exhale cycle (14s)

  // Focus Reset interactive state
  final Set<int> _checkedFocusSteps = {};
  bool _concentrationActive = false;
  int _concentrationRemaining = 45;
  int _selectedAnchorStep = 0;

  Timer? _ticker;

  static const _meditationDurations = [2, 5, 10];

  static const _bodyRelaxationSteps = [
    'Forehead & Eyes: Soften your brow and let your eyelids rest easily.',
    'Jaw & Neck: Unclench your teeth slightly and drop your shoulders away from your ears.',
    'Arms & Hands: Notice the weight of your hands resting comfortably.',
    'Chest & Breath: Allow each exhale to feel a fraction slower than the inhale.',
  ];

  static const _mindfulnessSteps = [
    'Find a steady posture. Notice where your feet or body meet support.',
    'Listen quietly to nearby sounds without labeling them good or bad.',
    'When a thought appears, notice it kindly like a cloud passing across a window.',
    'Gently return attention to the natural rhythm of breathing right here.',
  ];

  static const _focusResetChecklist = [
    'Silence or flip face-down non-essential phone notifications for this block.',
    'Close unused browser tabs so only your single next task stays visible.',
    'Look 20 feet away from your screen for 20 seconds to relax eye strain.',
    'Name one small, clear first action before starting work or study.',
  ];

  static const _focusRestorationTips = [
    (
      'After Interruptions',
      'Write a 5-word sticky note of where you stopped before switching tasks so re-entry takes seconds.'
    ),
    (
      '15-Minute Re-Entry Sprint',
      'Pick one tiny deliverable and aim for 15 calm minutes rather than forcing hours immediately.'
    ),
    (
      'Distraction Parking Lot',
      'Jot sudden unrelated ideas on scratch paper instead of chasing tabs mid-session.'
    ),
  ];

  int get _targetSeconds => _selectedMinutes * 60;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    _selectedMinutes = switch (widget.difficulty) {
      GameDifficulty.gentle => 2,
      GameDifficulty.balanced => 5,
      GameDifficulty.deepFocus => 10,
    };
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isPaused || _timerCompleted) return;
      setState(() {
        _elapsedSeconds++;
        _breathSecond = (_breathSecond + 1) % 14;
        if (_elapsedSeconds >= _targetSeconds) {
          _timerCompleted = true;
        }
        if (_section == FocusMeditationSection.focusReset &&
            _concentrationActive) {
          if (_concentrationRemaining > 0) {
            _concentrationRemaining--;
          } else {
            _concentrationActive = false;
            _selectedAnchorStep++;
          }
        }
      });
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulseController.dispose();
    AmbientAudioService.bridge.stop();
    super.dispose();
  }

  Future<void> _selectSound(AmbientSoundMode mode) async {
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

  void _togglePause() {
    setState(() => _isPaused = !_isPaused);
    AmbientAudioService.bridge.setPaused(_isPaused);
    if (_isPaused) {
      _pulseController.stop();
    } else {
      _pulseController.repeat(reverse: true);
    }
  }

  void _resetSession() {
    setState(() {
      _elapsedSeconds = 0;
      _breathSecond = 0;
      _timerCompleted = false;
      _isPaused = false;
      _concentrationActive = false;
      _concentrationRemaining = 45;
    });
    _pulseController.repeat(reverse: true);
    AmbientAudioService.bridge.setPaused(false);
  }

  String get _breathCue {
    if (_breathSecond < 4) return 'Inhale slowly (${4 - _breathSecond}s)';
    if (_breathSecond < 8) return 'Gentle pause (${8 - _breathSecond}s)';
    return 'Soft exhale (${14 - _breathSecond}s)';
  }

  void _completeSession() {
    AmbientAudioService.bridge.stop();
    final secs = max(_elapsedSeconds, 15);
    final progressRatio =
        (_elapsedSeconds / max(1, _targetSeconds)).clamp(0.0, 1.0);
    final routineBonus = _checkedFocusSteps.length * 6;
    final computedScore =
        (65 + (progressRatio * 25).round() + routineBonus).clamp(65, 100);
    final label = _section == FocusMeditationSection.meditation
        ? 'Meditation (${_selectedMinutes}m target) Completed'
        : 'Focus Reset (${_checkedFocusSteps.length}/${_focusResetChecklist.length} Prep Steps)';
    final metrics = GameResultMetrics(
      score: computedScore,
      maxScore: 100,
      difficulty: widget.difficulty,
      levelReached: _section == FocusMeditationSection.focusReset
          ? max(1, _checkedFocusSteps.length)
          : max(1, (_elapsedSeconds ~/ 60) + 1),
      highlightLabel: label,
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
    final progress = (_elapsedSeconds / max(1, _targetSeconds)).clamp(0.0, 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessGameHeader(
          modeLabel: 'Focus & Meditation',
          elapsedSeconds: _elapsedSeconds,
          progressText:
              '${(progress * 100).round()}% of ${_selectedMinutes}m',
          difficulty: widget.difficulty,
        ),
        const SizedBox(height: 10),

        // Progress Indicator
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor:
                isDark ? AppColors.darkSurface : const Color(0xFFE2ECF8),
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
          ),
        ),
        const SizedBox(height: 12),

        // Two Internal Sections: Meditation | Focus Reset
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                key: const Key('fm_section_meditation'),
                label: const Center(child: Text('Meditation')),
                selected: _section == FocusMeditationSection.meditation,
                onSelected: (_) => setState(
                  () => _section = FocusMeditationSection.meditation,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                key: const Key('fm_section_focus_reset'),
                label: const Center(child: Text('Focus Reset')),
                selected: _section == FocusMeditationSection.focusReset,
                onSelected: (_) => setState(
                  () => _section = FocusMeditationSection.focusReset,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Duration Selector Strip (2m / 5m / 10m)
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Session Length:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _meditationDurations.map((mins) {
                  final selected = _selectedMinutes == mins;
                  return ChoiceChip(
                    label:
                        Text('${mins}m', style: const TextStyle(fontSize: 11.5)),
                    selected: selected,
                    onSelected: (_) => setState(() {
                      _selectedMinutes = mins;
                      _timerCompleted = _elapsedSeconds >= _targetSeconds;
                    }),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_section == FocusMeditationSection.meditation)
          _buildMeditationSection(isDark, reducedMotion)
        else
          _buildFocusResetSection(isDark, reducedMotion),

        const SizedBox(height: 12),

        // Optional Ambient Sound Selector
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : const Color(0xFFF3F8FE),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? AppColors.darkDivider : const Color(0xFFD5E4F6),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.music_note_rounded,
                  size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: AmbientSoundMode.values.map((m) {
                    return ChoiceChip(
                      label:
                          Text(m.label, style: const TextStyle(fontSize: 11)),
                      selected: _soundMode == m,
                      onSelected: (_) => _selectSound(m),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Playback Controls + Completion
        LayoutBuilder(
          builder: (context, constraints) {
            final labelText = _timerCompleted
                ? 'Goal Reached • Complete Session'
                : 'Complete Practice';
            final painter = TextPainter(
              text: TextSpan(
                text: labelText,
                style: DefaultTextStyle.of(context).style.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
              ),
              maxLines: 1,
              textScaler: MediaQuery.textScalerOf(context),
              textDirection: Directionality.of(context),
            )..layout();
            final neededCtaW = painter.width + 36;
            const controlsW = 48 + 8 + 48 + 10;
            final fitsOneRow = (controlsW + neededCtaW) <= constraints.maxWidth;

            final pauseBtn = IconButton.filledTonal(
              onPressed: _togglePause,
              tooltip: _isPaused ? 'Resume timer' : 'Pause timer',
              icon: Icon(
                  _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded),
            );
            final resetBtn = IconButton.outlined(
              onPressed: _resetSession,
              tooltip: 'Restart timer',
              icon: const Icon(Icons.refresh_rounded, size: 20),
            );
            final completeBtn = ElevatedButton(
              key: const Key('fm_complete_btn'),
              onPressed: _completeSession,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 48),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                labelText,
                maxLines: fitsOneRow ? 1 : 2,
                softWrap: !fitsOneRow,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            );

            if (fitsOneRow) {
              return Row(
                children: [
                  pauseBtn,
                  const SizedBox(width: 8),
                  resetBtn,
                  const SizedBox(width: 10),
                  Expanded(child: completeBtn),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    pauseBtn,
                    const SizedBox(width: 12),
                    resetBtn,
                  ],
                ),
                const SizedBox(height: 10),
                completeBtn,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildMeditationSection(bool isDark, bool reducedMotion) {
    final activeSteps = _meditationMode == MeditationSubMode.bodyRelaxation
        ? _bodyRelaxationSteps
        : _mindfulnessSteps;
    final stepIdx = (_elapsedSeconds ~/ 18) % activeSteps.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Meditation Sub-Modes: Breathing | Body Relaxation | Mindfulness
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Guided Breathing',
                    style: TextStyle(fontSize: 11.5)),
                selected: _meditationMode == MeditationSubMode.breathing,
                onSelected: (_) => setState(
                  () => _meditationMode = MeditationSubMode.breathing,
                ),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Body Relaxation',
                    style: TextStyle(fontSize: 11.5)),
                selected: _meditationMode == MeditationSubMode.bodyRelaxation,
                onSelected: (_) => setState(
                  () => _meditationMode = MeditationSubMode.bodyRelaxation,
                ),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Mindfulness',
                    style: TextStyle(fontSize: 11.5)),
                selected: _meditationMode == MeditationSubMode.mindfulness,
                onSelected: (_) => setState(
                  () => _meditationMode = MeditationSubMode.mindfulness,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Calm Visual Orb Guidance
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [const Color(0xFF1A2942), const Color(0xFF132033)]
                  : [const Color(0xFFF4FAFF), const Color(0xFFE6F3FD)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.22),
            ),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 132,
                child: Center(
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (_, __) {
                      final scale = reducedMotion
                          ? 1.0
                          : (0.86 + _pulseController.value * 0.16);
                      return Container(
                        width: 122 * scale,
                        height: 122 * scale,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppColors.primary.withValues(alpha: 0.36),
                              const Color(0xFF10B981).withValues(alpha: 0.22),
                              Colors.transparent,
                            ],
                          ),
                        ),
                        child: Center(
                          child: Container(
                            width: 78 * scale,
                            height: 78 * scale,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDark
                                  ? AppColors.darkSurface
                                  : Colors.white.withValues(alpha: 0.94),
                              boxShadow: AppColors.softShadow,
                            ),
                            child: const Icon(
                              Icons.self_improvement_rounded,
                              size: 38,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (_meditationMode == MeditationSubMode.breathing) ...[
                Text(
                  _isPaused ? 'Paused' : _breathCue,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Beginner tip: breathe effortlessly through your nose and avoid forcing long holds.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ] else ...[
                Text(
                  _meditationMode == MeditationSubMode.bodyRelaxation
                      ? 'Step ${stepIdx + 1}/${activeSteps.length} • Unwind Tension'
                      : 'Mindful Presence Prompt ${stepIdx + 1}/${activeSteps.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF059669),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  activeSteps[stepIdx],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFocusResetSection(bool isDark, bool reducedMotion) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Focus Preparation Checklist & Distraction Reduction
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.darkDivider : const Color(0xFFD5E4F6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Focus Prep & Distraction Reset (${_checkedFocusSteps.length}/${_focusResetChecklist.length})',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              for (int i = 0; i < _focusResetChecklist.length; i++)
                Material(
                  color: Colors.transparent,
                  child: CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _checkedFocusSteps.contains(i),
                    activeColor: const Color(0xFF10B981),
                    onChanged: (val) => setState(() {
                      if (val == true) {
                        _checkedFocusSteps.add(i);
                      } else {
                        _checkedFocusSteps.remove(i);
                      }
                    }),
                    title: Text(
                      _focusResetChecklist[i],
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Guided 45-second Single-Point Concentration Exercise
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.26)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: 0.16),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${_concentrationRemaining}s',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Guided Attention Anchor'
                      '${_selectedAnchorStep > 0 ? ' (${_selectedAnchorStep}x done)' : ''}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _concentrationActive
                          ? 'Keep eyes relaxed on the dot. Notice distractions pass without opening tabs.'
                          : '45s quiet single-point warm-up before resuming study or work.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => setState(() {
                  if (_concentrationActive) {
                    _concentrationActive = false;
                  } else {
                    if (_concentrationRemaining <= 0) {
                      _concentrationRemaining = 45;
                    }
                    _concentrationActive = true;
                  }
                }),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                child: Text(
                  _concentrationActive ? 'Stop' : 'Start 45s',
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Practical Tips for Returning After Distractions
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : const Color(0xFFF5F9FF),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.darkDivider : const Color(0xFFD5E4F6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Returning to Work / Study Tips',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              for (final tip in _focusRestorationTips) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• ',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary)),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(
                              fontSize: 11.8,
                              height: 1.38,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.textSecondary,
                            ),
                            children: [
                              TextSpan(
                                text: '${tip.$1}: ',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              TextSpan(text: tip.$2),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
