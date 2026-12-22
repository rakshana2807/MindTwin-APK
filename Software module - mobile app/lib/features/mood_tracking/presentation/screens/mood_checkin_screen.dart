import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../../data/adaptive_mood_assessment_service.dart';
import '../../domain/mood_assessment_models.dart';
import '../widgets/dynamic_interaction_widgets.dart';
import '../widgets/emotional_world_3d.dart';

class MoodCheckinScreen extends ConsumerStatefulWidget {
  final String? preselectedMood;
  final AdaptiveMoodAssessmentService? assessmentService;

  const MoodCheckinScreen({
    super.key,
    this.preselectedMood,
    this.assessmentService,
  });

  @override
  ConsumerState<MoodCheckinScreen> createState() => _MoodCheckinScreenState();
}

class _MoodCheckinScreenState extends ConsumerState<MoodCheckinScreen> {
  late final AdaptiveMoodAssessmentService _assessmentService;

  String? _initialMood;
  final List<AssessmentTurn> _history = [];
  AdaptiveQuestion? _currentQuestion;
  AssessmentReflection? _reflection;
  bool _isLoadingStep = false;
  bool _isSaving = false;
  double _finalStressLevel = 4.0;
  String? _stepError;

  @override
  void initState() {
    super.initState();
    _assessmentService =
        widget.assessmentService ?? AdaptiveMoodAssessmentService();
    if (widget.preselectedMood != null &&
        widget.preselectedMood!.trim().isNotEmpty) {
      _initialMood = widget.preselectedMood!.trim();
    }
  }

  Future<void> _startFromEmotion(String mood) async {
    if (_isLoadingStep) return;
    setState(() {
      _initialMood = mood;
      _history.clear();
      _currentQuestion = null;
      _reflection = null;
      _stepError = null;
      _isLoadingStep = true;
    });

    await _fetchNextStep(latestAnswer: mood);
  }

  Future<void> _submitAnswer(String answer, {bool skipped = false}) async {
    if (_isLoadingStep || _currentQuestion == null || _initialMood == null) {
      return;
    }
    final q = _currentQuestion!;
    setState(() {
      _history.add(
        AssessmentTurn(
          question: q.question,
          answer: answer,
          answerType: q.answerType,
          category: q.category,
          skipped: skipped,
        ),
      );
      _isLoadingStep = true;
      _stepError = null;
    });

    await _fetchNextStep(latestAnswer: answer);
  }

  Future<void> _fetchNextStep({required String latestAnswer}) async {
    try {
      final user = ref.read(currentUserProvider);
      final step = await _assessmentService.nextStep(
        initialMood: _initialMood ?? 'Calm',
        history: List<AssessmentTurn>.unmodifiable(_history),
        latestAnswer: latestAnswer,
        userName: user?.fullName,
      );
      if (!mounted) return;
      setState(() {
        _isLoadingStep = false;
        if (step.isComplete && step.reflection != null) {
          _reflection = step.reflection;
          _currentQuestion = null;
          _finalStressLevel =
              step.reflection!.suggestedStressLevel.toDouble().clamp(1, 10);
        } else {
          _currentQuestion = step.nextQuestion;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingStep = false;
        _stepError = 'Could not load the next reflection step. Please retry or finish now.';
      });
    }
  }

  Future<void> _finishEarly() async {
    if (_isLoadingStep || _initialMood == null) return;
    setState(() {
      _isLoadingStep = true;
      _stepError = null;
    });
    try {
      final user = ref.read(currentUserProvider);
      final reflection = await _assessmentService.completeAssessment(
        initialMood: _initialMood!,
        history: List<AssessmentTurn>.unmodifiable(_history),
        userName: user?.fullName,
      );
      if (!mounted) return;
      setState(() {
        _isLoadingStep = false;
        _reflection = reflection;
        _currentQuestion = null;
        _finalStressLevel =
            reflection.suggestedStressLevel.toDouble().clamp(1, 10);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingStep = false);
    }
  }

  Future<void> _saveCheckin() async {
    final reflection = _reflection;
    if (reflection == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final tags = <String>{
        ...reflection.identifiedEmotions.take(4),
        if (reflection.secondaryMood != null) reflection.secondaryMood!,
      }.toList();
      final notes = [
        reflection.emotionalSummary,
        if (reflection.mainExperiences.isNotEmpty)
          'Shared: ${reflection.mainExperiences.join("; ")}',
      ].join('\n');

      await ref.read(moodEntriesProvider.notifier).addMood(
            mood: reflection.primaryMood,
            stressLevel: _finalStressLevel.round(),
            notes: notes.trim().isNotEmpty ? notes.trim() : null,
            tags: tags,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Check-in saved! Digital Twin & Sanctuary nourished (+10 XP).',
            ),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving check-in: $e'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;
    final atmo = EmotionalWorldAtmosphere.forMood(_initialMood, isDark: isDark);

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        title: const Text('Mood Check-in'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (_currentQuestion != null)
            TextButton(
              key: const Key('finish_assessment_early_btn'),
              onPressed: _isLoadingStep ? null : _finishEarly,
              child: const Text('Finish'),
            ),
          IconButton(
            icon: Icon(Icons.videocam_outlined, color: p.accentBlue),
            tooltip: 'Record Video Check-in',
            onPressed: () => context.push('/video-checkin'),
          ),
        ],
      ),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              atmo.topColor.withOpacity(0.55),
              p.canvasMid,
              p.canvasBottom,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: _reflection != null
                      ? _buildReflectionView(_reflection!, isDark)
                      : (_currentQuestion != null || _isLoadingStep)
                          ? _buildAdaptiveQuestionView(isDark, atmo)
                          : _buildInitialMoodView(isDark),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInitialMoodView(bool isDark) {
    return Column(
      key: const ValueKey('initial_mood_step'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'How are you feeling right now?',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tap a feeling to begin.',
          style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        _buildVideoCheckinBanner(),
        const SizedBox(height: 16),
        EmotionalWorld3DSelector(
          selectedMood: _initialMood,
          onEmotionSelected: _startFromEmotion,
        ),
        if (_initialMood != null) ...[
          const SizedBox(height: 16),
          CustomButton(
            text: 'Explore "$_initialMood" with Mindy',
            icon: Icons.auto_awesome_rounded,
            onPressed: () => _startFromEmotion(_initialMood!),
          ),
        ],
      ],
    );
  }

  Widget _buildVideoCheckinBanner() {
    return InkWell(
      key: const Key('mood_checkin_video_btn'),
      onTap: () => context.push('/video-checkin'),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withOpacity(0.22)),
        ),
        child: Row(
          children: [
            const Icon(Icons.videocam_rounded,
                color: AppColors.primary, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Prefer speaking freely? Record a private Video Check-in',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
            TextButton(
              key: const Key('mood_checkin_video_history_btn'),
              onPressed: () => context.push('/video-history'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Recordings',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.primary, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildAdaptiveQuestionView(
    bool isDark,
    EmotionalWorldAtmosphere atmo,
  ) {
    final q = _currentQuestion;
    return Column(
      key: ValueKey('question_step_${_history.length}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [atmo.topColor, atmo.midColor],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: atmo.accentGlow.withOpacity(0.28)),
          ),
          child: MindyCompanionHeader(
            mood: _initialMood,
            isThinking: _isLoadingStep,
            subtitle: '$_initialMood • Step ${_history.length + 1}',
          ),
        ),
        const SizedBox(height: 16),
        if (_isLoadingStep)
          const WellnessCard(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text(
                    'Mindy is tailoring the next question...',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (_stepError != null)
          WellnessCard(
            child: Column(
              children: [
                Text(_stepError!,
                    style: const TextStyle(color: AppColors.errorRed)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _finishEarly,
                        child: const Text('Finish & Reflect'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => _fetchNextStep(
                          latestAnswer: _history.isNotEmpty
                              ? _history.last.answer
                              : (_initialMood ?? 'Calm'),
                        ),
                        child: const Text('Retry'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else if (q != null) ...[
          WellnessCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  q.question,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.28,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                DynamicAnswerRenderer(
                  question: q,
                  isLoading: _isLoadingStep,
                  onSubmitAnswer: (ans) => _submitAnswer(ans),
                  onSkipQuestion: () =>
                      _submitAnswer('Skipped', skipped: true),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReflectionView(AssessmentReflection r, bool isDark) {
    return Column(
      key: const ValueKey('reflection_summary_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.spa_rounded, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your Wellness Reflection',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'You Reported: ${r.initialMood}',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              if (r.identifiedEmotions.isNotEmpty) ...[
                const Text(
                  'Emotions identified (AI-inferred from your answers):',
                  style:
                      TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: r.identifiedEmotions
                      .map((e) => Chip(label: Text(e)))
                      .toList(),
                ),
                const SizedBox(height: 10),
              ],
              if (r.mainExperiences.isNotEmpty) ...[
                const Text(
                  'Main experiences shared:',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                for (final exp in r.mainExperiences)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text('• $exp',
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.textSecondary)),
                  ),
                const SizedBox(height: 10),
              ],
              Text(
                r.mindyReflection,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Stress Level',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${_finalStressLevel.round()} / 10',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _finalStressLevel,
                min: 1,
                max: 10,
                divisions: 9,
                onChanged: (v) => setState(() => _finalStressLevel = v),
              ),
              if (r.recommendedActivityTitle != null) ...[
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => context.push('/activities'),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                      border:
                          Border.all(color: AppColors.primary.withOpacity(0.22)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.self_improvement_rounded,
                            color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Suggested Wellness Activity',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary),
                              ),
                              Text(
                                r.recommendedActivityTitle!,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: AppColors.primary),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'This is an emotional wellness reflection, not a medical diagnosis.',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        CustomButton(
          text: 'Save Check-in',
          icon: Icons.check_circle_outline_rounded,
          isLoading: _isSaving,
          onPressed: _saveCheckin,
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => context.go('/home'),
          child: const Text('Return to Dashboard'),
        ),
      ],
    );
  }
}
