import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/utils/date_formatter.dart';
import '../../../../../providers/app_providers.dart';
import '../../../domain/activity_models.dart';
import '../../../domain/journal_entry_model.dart';
import 'game_hud_widgets.dart';

/// Distraction-free reflective writing workspace supporting new entries and edits.
class ReflectiveJournalingWidget extends ConsumerStatefulWidget {
  final Function(int durationSeconds)? onFinish;
  final GameDifficulty difficulty;
  final Function(int durationSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final JournalEntry? existingEntry;
  final bool standaloneMode;
  final ValueChanged<JournalEntry>? onSaved;

  const ReflectiveJournalingWidget({
    super.key,
    this.onFinish,
    this.difficulty = GameDifficulty.gentle,
    this.onCompleteWithMetrics,
    this.existingEntry,
    this.standaloneMode = false,
    this.onSaved,
  });

  @override
  ConsumerState<ReflectiveJournalingWidget> createState() =>
      _ReflectiveJournalingWidgetState();
}

class _ReflectiveJournalingWidgetState
    extends ConsumerState<ReflectiveJournalingWidget> {
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _isSaving = false;
  bool _hasCompletedSave = false;

  late final String _entryId;
  late final DateTime _createdAt;
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  String? _selectedPrompt;
  String? _selectedMoodTag;

  static const List<String> _richPrompts = [
    'What emotion stayed with me longest today, and what triggered it?',
    'What moment challenged my patience or energy, and how did I respond?',
    'If I named one weight I am carrying today, what would it be?',
    'What helped me feel even slightly steadier or understood recently?',
    'What honest boundary or kindness do I need most right now?',
    'What shifted in my perspective between this morning and now?',
  ];

  static const List<String> _moodTags = [
    'Reflective',
    'Calm',
    'Stressed',
    'Grateful',
    'Tired',
    'Hopeful',
    'Uncertain',
  ];

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingEntry;
    final now = DateTime.now();
    _entryId = existing?.id ?? 'jrn_${now.microsecondsSinceEpoch}';
    _createdAt = existing?.createdAt ?? now;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _contentController = TextEditingController(text: existing?.content ?? '');
    _selectedPrompt = existing?.promptUsed;
    _selectedMoodTag = existing?.moodTag;

    if (!widget.standaloneMode && !_isEditing) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _elapsedSeconds++);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  bool get _canSave => _contentController.text.trim().length >= 4;

  Future<void> _saveJournal() async {
    if (_isSaving || !_canSave) return;
    setState(() => _isSaving = true);

    try {
      final uid = ref.read(currentUserIdProvider);
      final cleanContent = _contentController.text.trim();
      final rawTitle = _titleController.text.trim();
      final fallbackTitle = _selectedPrompt != null
          ? _selectedPrompt!.split('?').first.trim()
          : 'Reflection • ${DateFormatter.formatShortDate(_createdAt)}';
      final resolvedTitle =
          rawTitle.isNotEmpty ? rawTitle : fallbackTitle;

      final entry = JournalEntry(
        id: _entryId,
        userId: uid,
        title: resolvedTitle,
        content: cleanContent,
        promptUsed: _selectedPrompt,
        moodTag: _selectedMoodTag,
        createdAt: _createdAt,
        updatedAt: DateTime.now(),
      );

      final saved =
          await ref.read(journalsProvider.notifier).saveEntry(entry);

      // Record XP once for brand-new standalone creations (never for edits/reopens).
      if (widget.standaloneMode && !_isEditing && !_hasCompletedSave) {
        _hasCompletedSave = true;
        final words = cleanContent
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .length;
        final record = ActivityCompletionRecord(
          id: 'act-jrn-$_entryId',
          activityId: 'reflective-journaling',
          activityTitle: 'Reflective Journaling',
          completedAt: DateTime.now(),
          durationSeconds: max(_elapsedSeconds, 25),
          userFeedback: 'helpful',
          feedbackNote: 'Saved journal: ${saved.title}',
          contextSnapshot: GameResultMetrics(
            score: (72 + words * 2).clamp(72, 100),
            maxScore: 100,
            difficulty: widget.difficulty,
            levelReached: 1,
            highlightLabel: '$words Words Written',
          ).toSnapshot(),
        );
        await ref.read(activityHistoryProvider.notifier).logCompletion(record);
      }

      if (!mounted) return;
      _hasCompletedSave = true;
      widget.onSaved?.call(saved);

      if (!widget.standaloneMode) {
        final secs = max(_elapsedSeconds, 20);
        final words = cleanContent
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .length;
        final metrics = GameResultMetrics(
          score: (72 + words * 2).clamp(72, 100),
          maxScore: 100,
          difficulty: widget.difficulty,
          levelReached: 1,
          highlightLabel: '$words Words Saved to Your Journals',
        );
        if (widget.onCompleteWithMetrics != null) {
          widget.onCompleteWithMetrics!(secs, metrics);
        } else {
          widget.onFinish?.call(secs);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateText = DateFormatter.formatDate(_createdAt);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.standaloneMode && !_isEditing) ...[
          WellnessGameHeader(
            modeLabel: 'Reflective Journal',
            elapsedSeconds: _elapsedSeconds,
            progressText: dateText,
            difficulty: widget.difficulty,
          ),
          const SizedBox(height: 10),
        ] else ...[
          Row(
            children: [
              const Icon(Icons.calendar_today_rounded,
                  size: 14, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _isEditing
                      ? 'Created $dateText • Editing saves without extra XP'
                      : 'Today • $dateText',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],

        // Title Input
        TextField(
          key: const Key('journal_title_input'),
          controller: _titleController,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Journal Title',
            hintText: 'Name this reflection (optional)...',
            filled: true,
            fillColor: isDark ? AppColors.darkSurface : Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Reflection Prompts Selector
        Text(
          'Guided Prompt (Optional — tap to inspire reflection)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color:
                isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _richPrompts.map((p) {
              final selected = _selectedPrompt == p;
              final shortLabel = p.length > 34 ? '${p.substring(0, 32)}...' : p;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(shortLabel, style: const TextStyle(fontSize: 11)),
                  selected: selected,
                  onSelected: (v) =>
                      setState(() => _selectedPrompt = v ? p : null),
                ),
              );
            }).toList(),
          ),
        ),
        if (_selectedPrompt != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
            ),
            child: Text(
              _selectedPrompt!,
              style: TextStyle(
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
                color:
                    isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),

        // Distraction-Free Writing Area
        TextField(
          key: const Key('journal_content_input'),
          controller: _contentController,
          minLines: 5,
          maxLines: 9,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Your Private Reflection',
            alignLabelWithHint: true,
            hintText:
                'Write freely without judging your thoughts or rushing...',
            filled: true,
            fillColor: isDark ? AppColors.darkSurface : Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Optional Mood Tag
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _moodTags.map((tag) {
            return ChoiceChip(
              label: Text(tag, style: const TextStyle(fontSize: 11)),
              selected: _selectedMoodTag == tag,
              onSelected: (v) =>
                  setState(() => _selectedMoodTag = v ? tag : null),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            key: const Key('journal_save_btn'),
            onPressed: (!_canSave || _isSaving) ? null : _saveJournal,
            icon: Icon(
              _isEditing ? Icons.check_rounded : Icons.book_rounded,
              size: 18,
            ),
            label: Text(
              _isSaving
                  ? 'Saving...'
                  : _isEditing
                      ? 'Save Changes'
                      : (_canSave
                          ? 'Save Journal Entry'
                          : 'Write a few words to save'),
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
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
