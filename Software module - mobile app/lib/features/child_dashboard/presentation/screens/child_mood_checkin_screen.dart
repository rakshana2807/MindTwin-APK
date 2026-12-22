import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';
import '../../../mood_tracking/data/adaptive_mood_assessment_service.dart';
import '../../../mood_tracking/domain/mood_assessment_models.dart';
import '../../../mood_tracking/presentation/widgets/dynamic_interaction_widgets.dart';
import '../theme/child_clay_theme.dart';

class ChildMoodCheckinScreen extends ConsumerStatefulWidget {
  final String? preselectedMood;

  const ChildMoodCheckinScreen({super.key, this.preselectedMood});

  @override
  ConsumerState<ChildMoodCheckinScreen> createState() =>
      _ChildMoodCheckinScreenState();
}

class _ChildMoodCheckinScreenState
    extends ConsumerState<ChildMoodCheckinScreen> {
  final TextEditingController _noteController = TextEditingController();
  final AdaptiveMoodAssessmentService _assessmentService =
      AdaptiveMoodAssessmentService();

  String? _selectedMood;
  int _intensity = 4;
  bool _isSaving = false;
  bool _savedSuccess = false;
  String? _errorMsg;

  // Optional Mindy adaptive exploration
  bool _exploringWithMindy = false;
  bool _loadingStep = false;
  final List<AssessmentTurn> _history = [];
  AdaptiveQuestion? _currentQuestion;
  AssessmentReflection? _reflection;

  static const _moods = [
    (label: 'Happy', emoji: '😄', color: Color(0xFFF59E0B)),
    (label: 'Calm', emoji: '😌', color: Color(0xFF10B981)),
    (label: 'Okay', emoji: '🙂', color: Color(0xFF67E8F9)),
    (label: 'Sad', emoji: '😢', color: Color(0xFF60A5FA)),
    (label: 'Worried', emoji: '😟', color: Color(0xFFA855F7)),
    (label: 'Angry', emoji: '😠', color: Color(0xFFF472D0)),
    (label: 'Tired', emoji: '😴', color: Color(0xFF94A3B8)),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.preselectedMood != null &&
        widget.preselectedMood!.trim().isNotEmpty) {
      _selectedMood = widget.preselectedMood!.trim();
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submitDirectCheckin() async {
    final mood = _selectedMood;
    if (mood == null || _isSaving) return;
    setState(() {
      _isSaving = true;
      _errorMsg = null;
    });
    try {
      final note = _noteController.text.trim();
      await ref.read(moodEntriesProvider.notifier).addMood(
            mood: mood,
            stressLevel: _intensity,
            notes: note.isNotEmpty ? note : null,
            tags: [mood, 'child_checkin'],
          );
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _savedSuccess = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMsg = 'Could not save check-in. Please try again.';
      });
    }
  }

  Future<void> _startMindyExplore() async {
    final mood = _selectedMood;
    if (mood == null || _loadingStep) return;
    setState(() {
      _exploringWithMindy = true;
      _loadingStep = true;
      _history.clear();
      _reflection = null;
      _errorMsg = null;
    });
    await _loadNextStep(mood);
  }

  Future<void> _loadNextStep(String latestAnswer) async {
    try {
      final user = ref.read(currentUserProvider);
      final step = await _assessmentService.nextStep(
        initialMood: _selectedMood ?? 'Calm',
        history: List<AssessmentTurn>.unmodifiable(_history),
        latestAnswer: latestAnswer,
        userName: user?.fullName,
      );
      if (!mounted) return;
      setState(() {
        _loadingStep = false;
        if (step.isComplete && step.reflection != null) {
          _reflection = step.reflection;
          _currentQuestion = null;
          _intensity = step.reflection!.suggestedStressLevel.clamp(1, 10);
        } else {
          _currentQuestion = step.nextQuestion;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingStep = false;
        _errorMsg = 'Mindy had trouble loading the next step.';
      });
    }
  }

  Future<void> _submitAdaptiveAnswer(String ans, {bool skipped = false}) async {
    final q = _currentQuestion;
    if (q == null || _loadingStep) return;
    setState(() {
      _history.add(
        AssessmentTurn(
          question: q.question,
          answer: ans,
          answerType: q.answerType,
          category: q.category,
          skipped: skipped,
        ),
      );
      _loadingStep = true;
    });
    await _loadNextStep(ans);
  }

  Future<void> _saveReflectionCheckin() async {
    final r = _reflection;
    if (r == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final note = _noteController.text.trim();
      final combinedNotes = [
        r.emotionalSummary,
        if (note.isNotEmpty) note,
      ].join('\n');
      await ref.read(moodEntriesProvider.notifier).addMood(
            mood: r.primaryMood,
            stressLevel: _intensity,
            notes: combinedNotes.trim(),
            tags: [r.primaryMood, ...r.identifiedEmotions.take(3)],
          );
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _savedSuccess = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMsg = 'Could not save your reflection. Please retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ChildClayIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back',
                        onTap: () => context.pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Mood Check-in',
                          style: ChildClayText.title(20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  if (_savedSuccess)
                    _buildSuccessCard()
                  else if (_exploringWithMindy)
                    _buildAdaptiveExplorerCard()
                  else
                    _buildMoodSelectionForm(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMoodSelectionForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChildClayCard(
          backgroundColor: ChildClayColors.deepPurple,
          child: Row(
            children: [
              const ChildAssetAvatar(
                assetPath: 'assets/child/mood_hero.png',
                size: 68,
                borderRadius: 20,
                borderColor: ChildClayColors.cyanAccent,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'How are you feeling?',
                      style: ChildClayText.title(19),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pick a feeling below to save your check-in and water your garden!',
                      style: ChildClayText.body(13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: _moods.map((m) {
            final selected = _selectedMood == m.label;
            return SizedBox(
              width: 102,
              child: ChildClayCard(
                key: Key('child_mood_option_${m.label}'),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                borderRadius: 20,
                backgroundColor: selected
                    ? ChildClayColors.primaryCta
                    : ChildClayColors.cardBg,
                borderColor: selected
                    ? ChildClayColors.cyanAccent
                    : m.color.withOpacity(0.45),
                glow: selected,
                onTap: () => setState(() => _selectedMood = m.label),
                child: Column(
                  children: [
                    Text(m.emoji, style: const TextStyle(fontSize: 28)),
                    const SizedBox(height: 4),
                    Text(
                      m.label,
                      style: ChildClayText.label(
                        13,
                        color: selected
                            ? ChildClayColors.whiteText
                            : ChildClayColors.lavenderText,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),

        // Intensity Slider (1-10)
        ChildClayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'How strong is it?',
                    style: ChildClayText.title(15.5),
                  ),
                  Text(
                    '$_intensity / 10',
                    style: ChildClayText.label(
                      14,
                      color: ChildClayColors.cyanAccent,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _intensity.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                activeColor: ChildClayColors.cyanAccent,
                inactiveColor: ChildClayColors.secondaryBg,
                onChanged: (v) => setState(() => _intensity = v.round()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Optional Note
        TextField(
          key: const Key('child_mood_note_field'),
          controller: _noteController,
          maxLines: 3,
          minLines: 2,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Add a quick note (optional)...',
            hintStyle: const TextStyle(color: ChildClayColors.lavenderText),
            filled: true,
            fillColor: ChildClayColors.cardBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(
                color: ChildClayColors.outlineGlow.withOpacity(0.4),
              ),
            ),
          ),
        ),
        if (_errorMsg != null) ...[
          const SizedBox(height: 10),
          Text(
            _errorMsg!,
            style: ChildClayText.label(13, color: ChildClayColors.neonPink),
          ),
        ],
        const SizedBox(height: 18),

        ChildClayButton(
          key: const Key('child_save_mood_btn'),
          label: _isSaving ? 'Saving...' : 'Save Check-in (+10 XP)',
          icon: Icons.check_rounded,
          onPressed: (_selectedMood == null || _isSaving)
              ? null
              : _submitDirectCheckin,
        ),
        const SizedBox(height: 10),
        ChildClayButton(
          label: 'Explore Deeper with Mindy',
          icon: Icons.auto_awesome_rounded,
          primary: false,
          onPressed: (_selectedMood == null || _isSaving)
              ? null
              : _startMindyExplore,
        ),
      ],
    );
  }

  Widget _buildAdaptiveExplorerCard() {
    if (_loadingStep) {
      return ChildClayCard(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        child: Column(
          children: [
            const CircularProgressIndicator(color: ChildClayColors.cyanAccent),
            const SizedBox(height: 14),
            Text(
              'Mindy is thinking of the next question...',
              style: ChildClayText.body(14.5),
            ),
          ],
        ),
      );
    }

    if (_reflection != null) {
      final r = _reflection!;
      return ChildClayCard(
        backgroundColor: ChildClayColors.deepPurple,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Mindy Reflection ✨', style: ChildClayText.title(19)),
            const SizedBox(height: 10),
            Text(r.emotionalSummary, style: ChildClayText.body(14.5)),
            const SizedBox(height: 10),
            Text(
              r.mindyReflection,
              style: ChildClayText.body(14, color: ChildClayColors.cyanAccent),
            ),
            const SizedBox(height: 18),
            ChildClayButton(
              label: _isSaving ? 'Saving...' : 'Save Check-in (+10 XP)',
              icon: Icons.check_rounded,
              onPressed: _isSaving ? null : _saveReflectionCheckin,
            ),
          ],
        ),
      );
    }

    final q = _currentQuestion;
    if (q == null) {
      return ChildClayCard(
        child: Column(
          children: [
            Text(
              _errorMsg ?? 'Ready to save your check-in!',
              style: ChildClayText.body(14),
            ),
            const SizedBox(height: 12),
            ChildClayButton(
              label: 'Save Check-in',
              onPressed: _submitDirectCheckin,
            ),
          ],
        ),
      );
    }

    return Theme(
      data: ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(
          primary: ChildClayColors.neonPurple,
          secondary: ChildClayColors.cyanAccent,
          surface: ChildClayColors.cardBg,
        ),
      ),
      child: ChildClayCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Step ${_history.length + 1} • $_selectedMood',
              style: ChildClayText.label(12, color: ChildClayColors.cyanAccent),
            ),
            const SizedBox(height: 6),
            Text(q.question, style: ChildClayText.title(18)),
            const SizedBox(height: 14),
            DynamicAnswerRenderer(
              question: q,
              isLoading: _loadingStep,
              onSubmitAnswer: (ans) => _submitAdaptiveAnswer(ans),
              onSkipQuestion: () =>
                  _submitAdaptiveAnswer('Skipped', skipped: true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessCard() {
    return ChildClayCard(
      key: const Key('child_mood_saved_card'),
      glow: true,
      backgroundColor: ChildClayColors.deepPurple,
      borderColor: ChildClayColors.cyanAccent,
      child: Column(
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            size: 52,
            color: ChildClayColors.cyanAccent,
          ),
          const SizedBox(height: 12),
          Text('Check-in Saved! +10 Star Dust ✨', style: ChildClayText.title(19)),
          const SizedBox(height: 8),
          Text(
            'Your mood ($_selectedMood) updated your Home Dashboard, Mood History, Insights, and Magic Garden!',
            textAlign: TextAlign.center,
            style: ChildClayText.body(14),
          ),
          const SizedBox(height: 18),
          ChildClayButton(
            label: 'View Mood History',
            icon: Icons.calendar_month_rounded,
            onPressed: () => context.pushReplacement('/child/mood-history'),
          ),
          const SizedBox(height: 10),
          ChildClayButton(
            label: 'Back to Home',
            primary: false,
            onPressed: () => context.go('/home'),
          ),
        ],
      ),
    );
  }
}
