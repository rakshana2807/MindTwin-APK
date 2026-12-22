import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/widgets/responsive_action_buttons.dart';
import '../../../domain/activity_models.dart';

export '../../../../../core/widgets/responsive_action_buttons.dart';

/// Shared compact HUD for all MindTwin interactive wellness mini-games.
class WellnessGameHeader extends StatelessWidget {
  final String modeLabel;
  final int elapsedSeconds;
  final int? score;
  final String? progressText;
  final GameDifficulty difficulty;
  final VoidCallback? onStepOut;

  const WellnessGameHeader({
    super.key,
    required this.modeLabel,
    required this.elapsedSeconds,
    this.score,
    this.progressText,
    this.difficulty = GameDifficulty.gentle,
    this.onStepOut,
  });

  String _formatTime(int secs) {
    final m = secs ~/ 60;
    final s = secs % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isChild =
        Theme.of(context).scaffoldBackgroundColor == const Color(0xFF100B24);
    final accent = isChild ? const Color(0xFFA855F7) : AppColors.primary;
    final pillBg = isChild
        ? const Color(0xFF25194B)
        : (isDark ? AppColors.darkSurface : const Color(0xFFF3F4F6));
    final pillText = isChild
        ? Colors.white
        : (isDark ? AppColors.darkTextPrimary : const Color(0xFF374151));
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sports_esports_rounded, size: 14, color: accent),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  '$modeLabel • ${difficulty.label}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: isChild
                        ? const Color(0xFF67E8F9)
                        : (isDark ? AppColors.primaryLight : AppColors.primaryDark),
                  ),
                ),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (progressText != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  progressText!,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: pillText,
                  ),
                ),
              ),
            if (score != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Score $score',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF059669),
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _formatTime(elapsedSeconds),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : const Color(0xFF4B5563),
                ),
              ),
            ),
            if (onStepOut != null)
              TextButton(
                onPressed: onStepOut,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Rest',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Calm difficulty selector strip for pre-game selection.
class GameDifficultySelector extends StatelessWidget {
  final GameDifficulty selected;
  final Function(GameDifficulty) onChanged;

  const GameDifficultySelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScaler = MediaQuery.textScalerOf(context);
    final baseStyle = DefaultTextStyle.of(context).style.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.bold,
        );
    final textDirection = Directionality.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.hasBoundedWidth && constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 320.0;
        const itemPadding = 16.0;
        final slotW = (maxW - 18) / GameDifficulty.values.length;

        final allFitInRow = GameDifficulty.values.every((diff) {
          final painter = TextPainter(
            text: TextSpan(text: diff.label, style: baseStyle),
            maxLines: 1,
            textScaler: textScaler,
            textDirection: textDirection,
          )..layout();
          return (painter.width + itemPadding) <= slotW;
        });

        Widget buildPill(GameDifficulty diff, {bool constrainedWidth = false}) {
          final active = diff == selected;
          final child = InkWell(
            onTap: () => onChanged(diff),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 42),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              decoration: BoxDecoration(
                color: active
                    ? AppColors.primary
                    : (isDark ? AppColors.darkSurface : AppColors.surface),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: active
                      ? AppColors.primary
                      : (isDark ? AppColors.darkDivider : AppColors.divider),
                ),
              ),
              child: Center(
                widthFactor: constrainedWidth ? 1.0 : null,
                child: Text(
                  diff.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.bold : FontWeight.w500,
                    color: active
                        ? Colors.white
                        : (isDark
                            ? AppColors.darkTextPrimary
                            : const Color(0xFF4B5563)),
                  ),
                ),
              ),
            ),
          );
          return child;
        }

        if (allFitInRow) {
          return Row(
            children: GameDifficulty.values
                .map(
                  (diff) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: buildPill(diff),
                    ),
                  ),
                )
                .toList(),
          );
        }

        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: GameDifficulty.values
              .map((diff) => buildPill(diff, constrainedWidth: true))
              .toList(),
        );
      },
    );
  }
}

/// Calm completion summary card with score, replay option, and healthy continue action.
class GameCompletionBanner extends StatelessWidget {
  final GameResultMetrics metrics;
  final int elapsedSeconds;
  final VoidCallback onReplay;
  final VoidCallback onClaimAndFinish;

  const GameCompletionBanner({
    super.key,
    required this.metrics,
    required this.elapsedSeconds,
    required this.onReplay,
    required this.onClaimAndFinish,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withOpacity(isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF10B981).withOpacity(0.45)),
      ),
      child: Column(
        children: [
          const Text('✨ Session Complete',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF059669))),
          const SizedBox(height: 6),
          Text(
            '${metrics.score}/${metrics.maxScore} (${metrics.accuracyPercent}%) • ${metrics.highlightLabel}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${metrics.difficulty.label} Mode • Completed in ${elapsedSeconds}s',
            style: TextStyle(
              fontSize: 12,
              color:
                  isDark ? AppColors.darkTextSecondary : const Color(0xFF4B5563),
            ),
          ),
          const SizedBox(height: 14),
          ResponsiveActionButtons(
            stackPrimaryFirst: true,
            actions: [
              ResponsiveActionButtonSpec(
                label: 'Replay',
                icon: Icons.replay_rounded,
                onPressed: onReplay,
                variant: ResponsiveButtonVariant.outlined,
              ),
              ResponsiveActionButtonSpec(
                label: 'Save & Finish',
                icon: Icons.check_circle_outline_rounded,
                onPressed: onClaimAndFinish,
                variant: ResponsiveButtonVariant.emerald,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shared secondary control strip for Pause/Resume, Restart, Personal Best,
/// and Reduced Motion accessibility support across Adult Mode interactive games.
class WellnessGameControlsBar extends StatelessWidget {
  final bool isPaused;
  final bool reducedMotion;
  final int? personalBestScore;
  final VoidCallback? onTogglePause;
  final VoidCallback onRestart;
  final VoidCallback onToggleReducedMotion;

  const WellnessGameControlsBar({
    super.key,
    required this.isPaused,
    required this.reducedMotion,
    this.personalBestScore,
    this.onTogglePause,
    required this.onRestart,
    required this.onToggleReducedMotion,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (onTogglePause != null)
              OutlinedButton.icon(
                key: const Key('game_pause_resume_btn'),
                onPressed: onTogglePause,
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: const Size(0, 44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: Icon(
                  isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  size: 16,
                ),
                label: Text(
                  isPaused ? 'Resume' : 'Pause',
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            OutlinedButton.icon(
              key: const Key('game_restart_btn'),
              onPressed: onRestart,
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minimumSize: const Size(0, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.replay_rounded, size: 15),
              label: const Text(
                'Restart',
                maxLines: 1,
                softWrap: false,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (personalBestScore != null && personalBestScore! > 0)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Best: $personalBestScore',
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB45309),
                  ),
                ),
              ),
            InkWell(
              key: const Key('game_reduced_motion_btn'),
              onTap: onToggleReducedMotion,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: reducedMotion
                      ? AppColors.primary.withOpacity(0.14)
                      : (isDark
                          ? AppColors.darkSurface
                          : const Color(0xFFF3F4F6)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.accessibility_new_rounded,
                      size: 13,
                      color: reducedMotion
                          ? AppColors.primary
                          : AppColors.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      reducedMotion ? 'Gentle Motion' : 'Motion On',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: reducedMotion
                            ? AppColors.primary
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class GamePausedNoticeCard extends StatelessWidget {
  final VoidCallback onResume;

  const GamePausedNoticeCard({
    super.key,
    required this.onResume,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('game_paused_overlay'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF5F3FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withOpacity(0.35)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.pause_circle_outline_rounded,
              size: 42, color: AppColors.primary),
          const SizedBox(height: 10),
          Text(
            'Session Paused',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Take a calm breath whenever you need. Your progress is safe.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onResume,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(164, 48),
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text(
              'Resume',
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ],
      ),
    );
  }
}
