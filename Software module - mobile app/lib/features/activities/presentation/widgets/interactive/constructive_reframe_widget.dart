import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/utils/date_formatter.dart';
import '../../../../../providers/app_providers.dart';
import '../../../domain/activity_models.dart';
import '../../../domain/reframe_entry_model.dart';
import 'game_hud_widgets.dart';

/// Grounded Constructive Reframe studio: honors difficult emotions while exploring
/// alternative evidence and crafting a balanced, non-forced realistic reframe.
class ConstructiveReframeWidget extends ConsumerStatefulWidget {
  final Function(int durationSeconds)? onFinish;
  final GameDifficulty difficulty;
  final Function(int durationSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final ReframeEntry? existingEntry;
  final bool standaloneMode;
  final ValueChanged<ReframeEntry>? onSaved;

  const ConstructiveReframeWidget({
    super.key,
    this.onFinish,
    this.difficulty = GameDifficulty.gentle,
    this.onCompleteWithMetrics,
    this.existingEntry,
    this.standaloneMode = false,
    this.onSaved,
  });

  @override
  ConsumerState<ConstructiveReframeWidget> createState() =>
      _ConstructiveReframeWidgetState();
}

class _ConstructiveReframeWidgetState
    extends ConsumerState<ConstructiveReframeWidget> {
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _isSaving = false;
  bool _hasCompletedSave = false;

  late final String _entryId;
  late final DateTime _createdAt;
  late final TextEditingController _situationCtrl;
  late final TextEditingController _unhelpfulCtrl;
  late final TextEditingController _perspectiveCtrl;
  late final TextEditingController _reframeCtrl;

  String _selectedEmotion = 'Anxious';
  int _emotionIntensity = 5;

  static const List<String> _emotions = [
    'Anxious',
    'Overwhelmed',
    'Frustrated',
    'Self-Critical',
    'Sad',
    'Pressured',
    'Uncertain',
    'Discouraged',
  ];

  static const List<String> _unhelpfulPatterns = [
    'All-or-nothing expectation',
    'Worst-case prediction',
    'Assuming what others think',
    'Harsh self-blame',
    '"Should" pressure',
  ];

  static const List<String> _perspectivePrompts = [
    'What facts or context might my stressed brain be overlooking?',
    'What would I tell a close friend in this exact moment with honesty?',
    'Even if this remains difficult right now, what is still true and workable?',
  ];

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingEntry;
    final now = DateTime.now();
    _entryId = existing?.id ?? 'rfr_${now.microsecondsSinceEpoch}';
    _createdAt = existing?.createdAt ?? now;
    _situationCtrl =
        TextEditingController(text: existing?.situationOrThought ?? '');
    _unhelpfulCtrl =
        TextEditingController(text: existing?.unhelpfulThought ?? '');
    _perspectiveCtrl =
        TextEditingController(text: existing?.alternativePerspective ?? '');
    _reframeCtrl =
        TextEditingController(text: existing?.balancedReframe ?? '');
    _selectedEmotion = existing?.emotion ?? 'Anxious';
    _emotionIntensity = existing?.emotionIntensity ?? 5;

    if (!widget.standaloneMode && !_isEditing) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _elapsedSeconds++);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _situationCtrl.dispose();
    _unhelpfulCtrl.dispose();
    _perspectiveCtrl.dispose();
    _reframeCtrl.dispose();
    super.dispose();
  }

  bool get _canSave =>
      _situationCtrl.text.trim().length >= 3 &&
      _reframeCtrl.text.trim().length >= 4;

  Future<void> _saveReframe() async {
    if (_isSaving || !_canSave) return;
    setState(() => _isSaving = true);

    try {
      final uid = ref.read(currentUserIdProvider);
      final entry = ReframeEntry(
        id: _entryId,
        userId: uid,
        situationOrThought: _situationCtrl.text.trim(),
        emotion: _selectedEmotion,
        emotionIntensity: _emotionIntensity,
        unhelpfulThought: _unhelpfulCtrl.text.trim().isNotEmpty
            ? _unhelpfulCtrl.text.trim()
            : 'Automatic tense assumption',
        alternativePerspective: _perspectiveCtrl.text.trim().isNotEmpty
            ? _perspectiveCtrl.text.trim()
            : 'Stepping back to weigh wider evidence',
        balancedReframe: _reframeCtrl.text.trim(),
        createdAt: _createdAt,
        updatedAt: DateTime.now(),
      );

      final saved =
          await ref.read(reframesProvider.notifier).saveEntry(entry);

      // Record XP once only for brand-new standalone creations (never for edits).
      if (widget.standaloneMode && !_isEditing && !_hasCompletedSave) {
        _hasCompletedSave = true;
        final record = ActivityCompletionRecord(
          id: 'act-rfr-$_entryId',
          activityId: 'constructive-reframe',
          activityTitle: 'Constructive Reframe',
          completedAt: DateTime.now(),
          durationSeconds: max(_elapsedSeconds, 25),
          userFeedback: 'helpful',
          feedbackNote: 'Balanced reframe saved (${saved.emotion})',
          contextSnapshot: GameResultMetrics(
            score: 90,
            maxScore: 100,
            difficulty: widget.difficulty,
            levelReached: 1,
            highlightLabel: 'Balanced Reframe Saved',
          ).toSnapshot(),
        );
        await ref.read(activityHistoryProvider.notifier).logCompletion(record);
      }

      if (!mounted) return;
      _hasCompletedSave = true;
      widget.onSaved?.call(saved);

      if (!widget.standaloneMode) {
        final secs = max(_elapsedSeconds, 20);
        final metrics = GameResultMetrics(
          score: 92,
          maxScore: 100,
          difficulty: widget.difficulty,
          levelReached: 1,
          highlightLabel: 'Saved to Your Reframes',
        );
        if (widget.onCompleteWithMetrics != null) {
          widget.onCompleteWithMetrics!(secs, metrics);
        } else {
          widget.onFinish?.call(secs);
        }
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.standaloneMode && !_isEditing) ...[
          WellnessGameHeader(
            modeLabel: 'Constructive Reframe',
            elapsedSeconds: _elapsedSeconds,
            progressText: DateFormatter.formatShortDate(_createdAt),
            difficulty: widget.difficulty,
          ),
          const SizedBox(height: 10),
        ],

        // Validating non-toxic framing banner
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(12),
            border:
                Border.all(color: AppColors.primary.withValues(alpha: 0.24)),
          ),
          child: Text(
            'Difficult feelings are valid signals. The goal is balanced clarity—not forcing fake positivity.',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 1. Situation or Thought
        TextField(
          key: const Key('reframe_situation_input'),
          controller: _situationCtrl,
          maxLines: 2,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: '1. Situation or Thought',
            hintText: 'What happened or triggered this reaction?',
            filled: true,
            fillColor: isDark ? AppColors.darkSurface : Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Emotion Identification + Intensity
        Text(
          '2. Identify the Emotion',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _emotions.map((em) {
            return ChoiceChip(
              label: Text(em, style: const TextStyle(fontSize: 11.5)),
              selected: _selectedEmotion == em,
              onSelected: (_) => setState(() => _selectedEmotion = em),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              'Intensity: $_emotionIntensity/10',
              style: const TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            Expanded(
              child: Slider(
                value: _emotionIntensity.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                onChanged: (v) =>
                    setState(() => _emotionIntensity = v.round()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // 3. Identify Unhelpful Thought
        Text(
          '3. Spot the Unhelpful Thought',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _unhelpfulPatterns.map((pat) {
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text(pat, style: const TextStyle(fontSize: 11)),
                  onPressed: () {
                    setState(() {
                      if (_unhelpfulCtrl.text.trim().isEmpty) {
                        _unhelpfulCtrl.text = '$pat: ';
                      } else if (!_unhelpfulCtrl.text.contains(pat)) {
                        _unhelpfulCtrl.text =
                            '${_unhelpfulCtrl.text.trim()} ($pat)';
                      }
                    });
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('reframe_unhelpful_input'),
          controller: _unhelpfulCtrl,
          maxLines: 2,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Unhelpful Thought or Assumption',
            hintText: 'What automatic thought feels harsh or absolute?',
            filled: true,
            fillColor: isDark ? AppColors.darkSurface : Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),

        // 4. Explore Alternative Perspectives
        Text(
          '4. Explore Alternative Perspectives',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _perspectivePrompts.map((prompt) {
              final short =
                  prompt.length > 36 ? '${prompt.substring(0, 34)}...' : prompt;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text(short, style: const TextStyle(fontSize: 11)),
                  onPressed: () => setState(() {
                    if (_perspectiveCtrl.text.trim().isEmpty) {
                      _perspectiveCtrl.text = '$prompt\n';
                    }
                  }),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('reframe_perspective_input'),
          controller: _perspectiveCtrl,
          maxLines: 2,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Alternative Perspective / Evidence',
            hintText:
                'What else might be true alongside how hard this feels?',
            filled: true,
            fillColor: isDark ? AppColors.darkSurface : Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),

        // 5. Balanced Reframe
        TextField(
          key: const Key('reframe_balanced_input'),
          controller: _reframeCtrl,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: '5. Balanced Reframe',
            hintText:
                'Write a grounded, compassionate statement that feels honest...',
            filled: true,
            fillColor: isDark ? AppColors.darkSurface : Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 14),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            key: const Key('reframe_save_btn'),
            onPressed: (!_canSave || _isSaving) ? null : _saveReframe,
            icon: Icon(
              _isEditing ? Icons.check_rounded : Icons.psychology_rounded,
              size: 18,
            ),
            label: Text(
              _isSaving
                  ? 'Saving...'
                  : _isEditing
                      ? 'Save Updated Reframe'
                      : (_canSave
                          ? 'Save Constructive Reframe'
                          : 'Fill Situation & Balanced Reframe to save'),
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
