import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/activity_models.dart';
import '../../domain/game_progress_model.dart';
import 'interactive/calm_flow_widget.dart';
import 'interactive/constructive_reframe_widget.dart';
import 'interactive/mindful_bubble_pop_widget.dart';
import 'interactive/cloud_drawing_widget.dart';
import 'interactive/focus_meditation_widget.dart';
import 'interactive/focus_switch_widget.dart';
import 'interactive/gentle_focus_widget.dart';
import 'interactive/logic_escape_widget.dart';
import 'interactive/memory_match_widget.dart';
import 'interactive/memory_matrix_widget.dart';
import 'interactive/pattern_architect_widget.dart';
import 'interactive/pattern_puzzle_widget.dart';
import 'interactive/reflective_journaling_widget.dart';
import 'interactive/guided_interactive_practices.dart';
import 'interactive/game_hud_widgets.dart';

class ActivityModalSheet extends StatefulWidget {
  final ActivityItem activity;
  final Function(ActivityCompletionRecord) onComplete;
  final VoidCallback onClose;
  final ActivityGameStats? initialStats;
  final GameProgressRecord? initialGameProgress;
  final ValueChanged<int>? onLevelUnlocked;
  final bool isDailyXpCapReached;

  const ActivityModalSheet({
    super.key,
    required this.activity,
    required this.onComplete,
    required this.onClose,
    this.initialStats,
    this.initialGameProgress,
    this.onLevelUnlocked,
    this.isDailyXpCapReached = false,
  });

  @override
  State<ActivityModalSheet> createState() => _ActivityModalSheetState();
}

class _ActivityModalSheetState extends State<ActivityModalSheet> {
  String _phase = 'intro'; // 'intro', 'active', 'feedback'
  int _elapsedSeconds = 0;
  String? _selectedFeedback; // 'helpful', 'neutral', 'not_helpful'
  GameDifficulty _selectedDifficulty = GameDifficulty.gentle;
  GameResultMetrics? _lastMetrics;
  bool _hasSubmitted = false;
  bool _lockCanvasScroll = false;
  late final String _sessionRecordId =
      'act-${DateTime.now().microsecondsSinceEpoch}';
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _finishSession(int seconds, [GameResultMetrics? metrics]) {
    setState(() {
      _elapsedSeconds = seconds;
      _lastMetrics = metrics;
      _phase = 'feedback';
    });
  }

  void _submitFeedback() {
    if (_hasSubmitted) return;
    _hasSubmitted = true;
    final record = ActivityCompletionRecord(
      id: _sessionRecordId,
      activityId: widget.activity.id,
      activityTitle: widget.activity.title,
      completedAt: DateTime.now(),
      durationSeconds: _elapsedSeconds,
      userFeedback: _selectedFeedback ?? 'helpful',
      feedbackNote: _noteController.text.trim(),
      wasCompleted: true,
      contextSnapshot: _lastMetrics?.toSnapshot(),
    );
    widget.onComplete(record);
    widget.onClose();
  }

  bool get _isChild =>
      Theme.of(context).scaffoldBackgroundColor == const Color(0xFF100B24);

  bool get _isSenior =>
      Theme.of(context).scaffoldBackgroundColor == const Color(0xFFFFF9F2);

  Widget _buildIntro() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isChild = _isChild;
    final isSenior = _isSenior;
    final accent = isChild
        ? const Color(0xFFA855F7)
        : (isSenior ? const Color(0xFFEA580C) : AppColors.primary);
    final ctaBg = isChild
        ? const Color(0xFF6D28D9)
        : (isSenior ? const Color(0xFFEA580C) : AppColors.primary);
    final surfaceBg = isChild
        ? const Color(0xFF25194B)
        : (isSenior
            ? const Color(0xFFFFEDD5)
            : (isDark ? AppColors.darkSurface : AppColors.surface));
    final borderCol = isChild
        ? const Color(0xFF6D4AFF).withValues(alpha: 0.4)
        : (isSenior
            ? const Color(0xFFFED7AA)
            : (isDark ? AppColors.darkDivider : AppColors.divider));
    final textPrimary = isChild
        ? Colors.white
        : (isSenior
            ? const Color(0xFF3A2210)
            : (isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A)));
    final textSecondary = isChild
        ? const Color(0xFFD8C8F2)
        : (isSenior
            ? const Color(0xFF7C4A2D)
            : (isDark ? AppColors.darkTextSecondary : const Color(0xFF4B5563)));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${widget.activity.durationMinutes} min • ${widget.activity.practiceTypeLabel.toUpperCase()}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isChild
                        ? const Color(0xFF67E8F9)
                        : (isDark ? AppColors.primaryLight : AppColors.primaryDark),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: widget.onClose,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          widget.activity.title,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.activity.details,
          style: TextStyle(
            fontSize: 14,
            color: textSecondary,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderCol,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.spa_outlined,
                color: isChild ? const Color(0xFF67E8F9) : const Color(0xFF10B981),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.activity.benefitsSummary,
                  style: TextStyle(
                    fontSize: 12,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (widget.initialStats != null &&
            widget.initialStats!.sessionsPlayed > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.11),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.insights_rounded,
                    size: 16, color: Color(0xFF059669)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.initialStats!.bestScore > 0
                        ? 'Played ${widget.initialStats!.sessionsPlayed}x • Best Score ${widget.initialStats!.bestScore} (${widget.initialStats!.highestDifficulty})'
                        : 'Completed ${widget.initialStats!.sessionsPlayed} time${widget.initialStats!.sessionsPlayed == 1 ? '' : 's'} • Keep your steady rhythm',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFFA7F3D0)
                          : const Color(0xFF065F46),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (widget.initialGameProgress != null &&
            widget.initialGameProgress!.totalSessionsCompleted > 0) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Personal Best: ${widget.initialGameProgress!.personalBestScore} • '
                  'Level ${widget.initialGameProgress!.highestLevelUnlocked} • '
                  '${widget.initialGameProgress!.bestAccuracyPercent}% acc'
                  '${widget.initialGameProgress!.bestTimeSeconds != null ? ' • ${widget.initialGameProgress!.bestTimeSeconds}s fastest' : ''}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.primaryLight
                        : AppColors.primaryDark,
                  ),
                ),
                if (widget.initialGameProgress!.recentRuns.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Recent runs: ${widget.initialGameProgress!.recentRuns.take(3).map((r) => '${r.score}pts (${r.durationSeconds}s)').join(' • ')}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (widget.activity.isInteractiveModule) ...[
          const SizedBox(height: 16),
          Text(
            'CHOOSE COMFORTABLE PACE',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
              color:
                  isDark ? AppColors.darkTextSecondary : const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 8),
          GameDifficultySelector(
            selected: _selectedDifficulty,
            onChanged: (d) => setState(() => _selectedDifficulty = d),
          ),
        ],
        if (widget.isDailyXpCapReached) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.spa_rounded,
                    size: 16, color: Color(0xFFD97706)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Daily reward goal (${HealthyRewardPolicy.dailyRewardedSessionCap} sessions) met. Play gently anytime without pressure!',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark
                          ? const Color(0xFFFDE68A)
                          : const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => setState(() => _phase = 'active'),
            style: ElevatedButton.styleFrom(
              backgroundColor: ctaBg,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(
              widget.activity.isInteractiveModule
                  ? 'Play ${_selectedDifficulty.label} Mode'
                  : 'Start Practice',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActive() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    void completeWithMetrics(int secs, GameResultMetrics metrics) =>
        _finishSession(secs, metrics);

    Widget activeContent;
    switch (widget.activity.id) {
      case 'memory-matrix':
        activeContent = MemoryMatrixWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          personalBestScore:
              widget.initialGameProgress?.personalBestScore ?? 0,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'pattern-architect':
        activeContent = PatternArchitectWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          personalBestScore:
              widget.initialGameProgress?.personalBestScore ?? 0,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'focus-switch':
        activeContent = FocusSwitchWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          personalBestScore:
              widget.initialGameProgress?.personalBestScore ?? 0,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'logic-escape':
        activeContent = LogicEscapeWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          personalBestScore:
              widget.initialGameProgress?.personalBestScore ?? 0,
          initialUnlockedLevel:
              widget.initialGameProgress?.highestLevelUnlocked ?? 1,
          onLevelUnlocked: widget.onLevelUnlocked,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'calm-flow':
        activeContent = CalmFlowWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          sessionsCompleted:
              widget.initialGameProgress?.totalSessionsCompleted ?? 0,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'mindful-bubble-pop':
        activeContent = MindfulBubblePopWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'cloud-drawing':
        activeContent = CloudDrawingWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          onCompleteWithMetrics: completeWithMetrics,
          onCanvasInteractionChanged: (active) {
            if (_lockCanvasScroll != active && mounted) {
              setState(() => _lockCanvasScroll = active);
            }
          },
        );
        break;
      case 'memory-match':
        activeContent = MemoryMatchWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'pattern-puzzle':
        activeContent = PatternPuzzleWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'emotion-recognition':
        activeContent = EmotionRecognitionWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'gentle-focus':
        activeContent = GentleFocusGameWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          personalBestScore:
              widget.initialGameProgress?.personalBestScore ?? 0,
          initialUnlockedLevel:
              widget.initialGameProgress?.highestLevelUnlocked ?? 1,
          onLevelUnlocked: widget.onLevelUnlocked,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'focus-meditation':
        activeContent = FocusAndMeditationWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'reflective-journaling':
        activeContent = ReflectiveJournalingWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      case 'constructive-reframe':
        activeContent = ConstructiveReframeWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
      default:
        activeContent = FocusAndMeditationWidget(
          onFinish: _finishSession,
          difficulty: _selectedDifficulty,
          onCompleteWithMetrics: completeWithMetrics,
        );
        break;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                widget.activity.title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _isChild
                      ? Colors.white
                      : (isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A)),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: widget.onClose,
            ),
          ],
        ),
        const SizedBox(height: 12),
        activeContent,
      ],
    );
  }

  Widget _buildFeedback() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isChild = _isChild;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Center(
          child: Text('🎉', style: TextStyle(fontSize: 36)),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'Practice Complete!',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isChild
                  ? Colors.white
                  : (isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A)),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            'Completed in ${_elapsedSeconds}s — how did this session feel?',
            style: TextStyle(
              fontSize: 13,
              color: isChild
                  ? const Color(0xFFD8C8F2)
                  : (isDark ? AppColors.darkTextSecondary : const Color(0xFF6B7280)),
            ),
            textAlign: TextAlign.center,
          ),
        ),
        if (_lastMetrics != null) ...[
          const SizedBox(height: 10),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withOpacity(0.13),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Score ${_lastMetrics!.score}/${_lastMetrics!.maxScore} • ${_lastMetrics!.highlightLabel}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? const Color(0xFFA7F3D0)
                      : const Color(0xFF065F46),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),

        // Rating options
        LayoutBuilder(
          builder: (context, constraints) {
            final maxW = constraints.hasBoundedWidth && constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 320.0;
            const labels = ['Helpful', 'Neutral', 'Not for me'];
            final labelStyle = DefaultTextStyle.of(context).style.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                );
            final textScaler = MediaQuery.textScalerOf(context);
            final textDirection = Directionality.of(context);
            final slotW = (maxW - 16) / 3;
            final fitRow = labels.every((lbl) {
              final painter = TextPainter(
                text: TextSpan(text: lbl, style: labelStyle),
                maxLines: 1,
                textScaler: textScaler,
                textDirection: textDirection,
              )..layout();
              return (painter.width + 20) <= slotW;
            });

            final items = [
              _buildFeedbackOption(
                label: 'Helpful',
                icon: Icons.thumb_up_alt_rounded,
                color: const Color(0xFF10B981),
                value: 'helpful',
                compactHorizontalPadding: fitRow,
              ),
              _buildFeedbackOption(
                label: 'Neutral',
                icon: Icons.thumbs_up_down_rounded,
                color: AppColors.primary,
                value: 'neutral',
                compactHorizontalPadding: fitRow,
              ),
              _buildFeedbackOption(
                label: 'Not for me',
                icon: Icons.thumb_down_alt_rounded,
                color: const Color(0xFF9CA3AF),
                value: 'not_helpful',
                compactHorizontalPadding: fitRow,
              ),
            ];

            if (fitRow) {
              return Row(
                children: [
                  Expanded(child: items[0]),
                  const SizedBox(width: 8),
                  Expanded(child: items[1]),
                  const SizedBox(width: 8),
                  Expanded(child: items[2]),
                ],
              );
            }

            return Center(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: items,
              ),
            );
          },
        ),
        const SizedBox(height: 20),

        // Private Reflection Note
        TextField(
          controller: _noteController,
          maxLines: 2,
          decoration: InputDecoration(
            hintText: 'Private reflection notes (optional)...',
            filled: true,
            fillColor: isDark ? AppColors.darkSurface : AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Submit Button with Healthy Reward Policy Awareness
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _submitFeedback,
            style: ElevatedButton.styleFrom(
              backgroundColor: _isChild ? const Color(0xFF6D28D9) : AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(
              widget.isDailyXpCapReached
                  ? 'Save Reflection (Free Mindful Play)'
                  : 'Save Reflection & Earn +${HealthyRewardPolicy.baseSessionXP} XP',
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFeedbackOption({
    required String label,
    required IconData icon,
    required Color color,
    required String value,
    bool compactHorizontalPadding = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSelected = _selectedFeedback == value;
    return InkWell(
      onTap: () => setState(() => _selectedFeedback = value),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: EdgeInsets.symmetric(
          horizontal: compactHorizontalPadding ? 6 : 14,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.16)
              : (isDark ? AppColors.darkSurface : AppColors.surface),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? color
                : (isDark ? AppColors.darkDivider : AppColors.divider),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isSelected ? color : const Color(0xFF6B7280), size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected
                    ? color
                    : (isDark ? AppColors.darkTextSecondary : const Color(0xFF4B5563)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isChild = _isChild;
    final isSenior = _isSenior;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(22, 22, 22, 22 + bottomInset),
      decoration: BoxDecoration(
        color: isChild
            ? const Color(0xFF1A1238)
            : (isSenior
                ? const Color(0xFFFFF9F2)
                : (isDark ? AppColors.darkCard : Colors.white)),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        physics: _lockCanvasScroll
            ? const NeverScrollableScrollPhysics()
            : null,
        child: _phase == 'intro'
            ? _buildIntro()
            : _phase == 'active'
                ? _buildActive()
                : _buildFeedback(),
      ),
    );
  }
}

