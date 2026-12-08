import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../domain/activity_models.dart';
import '../../../../providers/app_providers.dart';
import '../widgets/activity_modal_sheet.dart';

export '../../../../providers/app_providers.dart'
    show activityHistoryProvider, ActivityHistoryNotifier;

class ActivitiesHubScreen extends ConsumerStatefulWidget {
  const ActivitiesHubScreen({super.key});

  @override
  ConsumerState<ActivitiesHubScreen> createState() => _ActivitiesHubScreenState();
}

class _ActivitiesHubScreenState extends ConsumerState<ActivitiesHubScreen> {
  String _selectedCategory = 'all';

  void _openActivityModal(ActivityItem activity) {
    final currentHistory =
        ref.read(activityHistoryProvider).value ?? const [];
    final stats = ActivityGameStats.fromRecords(activity.id, currentHistory);
    final capReached = HealthyRewardPolicy.isDailyCapReached(currentHistory);
    final progress = ref.read(gameProgressProvider)[activity.id];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return ActivityModalSheet(
          activity: activity,
          initialStats: stats,
          initialGameProgress: progress,
          onLevelUnlocked: (lvl) => ref
              .read(gameProgressProvider.notifier)
              .unlockLevel(activity.id, lvl),
          isDailyXpCapReached: capReached,
          onComplete: (record) async {
            final xpEarned = await ref
                .read(activityHistoryProvider.notifier)
                .logCompletion(record);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.celebration_rounded,
                        color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        xpEarned > 0
                            ? '${activity.title} completed! (+$xpEarned XP earned)'
                            : '${activity.title} completed! (Free Mindful Play)',
                      ),
                    ),
                  ],
                ),
                backgroundColor: const Color(0xFF10B981),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            );
          },
          onClose: () => Navigator.pop(modalContext),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;
    final history = ref.watch(activityHistoryProvider).value ?? const [];
    final journals = ref.watch(journalsProvider).valueOrNull ?? const [];
    final reframes = ref.watch(reframesProvider).valueOrNull ?? const [];
    final todaySessions = HealthyRewardPolicy.countTodaySessions(history);
    final capReached = HealthyRewardPolicy.isDailyCapReached(history);

    final filteredActivities = _selectedCategory == 'all'
        ? activityCatalog
        : _selectedCategory == 'interactive'
            ? activityCatalog.where((a) => a.isInteractiveModule).toList()
            : _selectedCategory == 'guided'
                ? activityCatalog.where((a) => !a.isInteractiveModule).toList()
                : activityCatalog
                    .where((a) => a.category == _selectedCategory)
                    .toList();

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        title: Text(
          'Wellness Activities',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: p.textPrimary,
            fontSize: 20,
          ),
        ),
        backgroundColor: p.canvasMid.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.history_rounded, color: p.accentBlue),
            onPressed: () => _showHistorySheet(context),
            tooltip: 'Activity History',
          ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Category Filter Pills
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildCategoryPill('all', 'All Practices'),
                        const SizedBox(width: 8),
                        _buildCategoryPill('interactive', 'Mini-Games'),
                        const SizedBox(width: 8),
                        _buildCategoryPill('guided', 'Guided Practices'),
                        const SizedBox(width: 8),
                        _buildCategoryPill('calming', 'Calming'),
                        const SizedBox(width: 8),
                        _buildCategoryPill('games', 'Games & Focus'),
                        const SizedBox(width: 8),
                        _buildCategoryPill('creative', 'Creative'),
                        const SizedBox(width: 8),
                        _buildCategoryPill('focus', 'Focus & Meditation'),
                        const SizedBox(width: 8),
                        _buildCategoryPill('reflection', 'Reflection'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Recommended for You Hero Card
                  _buildRecommendedHero(),
                  const SizedBox(height: 20),

                  // Activities Grid
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Explore Practices (${filteredActivities.length})',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: capReached
                              ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
                              : const Color(0xFF10B981).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          capReached
                              ? 'Daily XP Met ($todaySessions/${HealthyRewardPolicy.dailyRewardedSessionCap})'
                              : '$todaySessions/${HealthyRewardPolicy.dailyRewardedSessionCap} Daily XP',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: capReached
                                ? const Color(0xFFD97706)
                                : const Color(0xFF059669),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 620 ? 3 : 2;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredActivities.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: cols == 3 ? 0.92 : 0.84,
                        ),
                        itemBuilder: (context, index) {
                          final activity = filteredActivities[index];
                          final rawStats = ActivityGameStats.fromRecords(
                              activity.id, history);
                          final gp =
                              ref.watch(gameProgressProvider)[activity.id];
                          final stats = gp != null &&
                                  gp.totalSessionsCompleted > 0
                              ? ActivityGameStats(
                                  sessionsPlayed: gp.totalSessionsCompleted >
                                          rawStats.sessionsPlayed
                                      ? gp.totalSessionsCompleted
                                      : rawStats.sessionsPlayed,
                                  bestScore:
                                      gp.personalBestScore > rawStats.bestScore
                                          ? gp.personalBestScore
                                          : rawStats.bestScore,
                                  highestDifficulty: rawStats.highestDifficulty,
                                )
                              : rawStats;
                          return _buildActivityCard(activity, isDark, stats);
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  _buildReflectionArchivesSection(
                    context,
                    p,
                    journalCount: journals.length,
                    reframeCount: reframes.length,
                  ),
                  const SizedBox(height: 36),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryPill(String id, String label) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isSelected = _selectedCategory == id;
    return InkWell(
      onTap: () => setState(() => _selectedCategory = id),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: AppColors.primaryGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isSelected ? null : p.cardTop,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppColors.primary : p.rimBorder,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : p.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildRecommendedHero() {
    final twin = ref.watch(digitalTwinProvider).value;
    final history = ref.watch(activityHistoryProvider).value ?? const [];
    final recommendations =
        ref.read(activityRepositoryProvider).getRecommendedActivities(twin, history);
    final topActivity =
        recommendations.isNotEmpty ? recommendations.first : activityCatalog.first;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryLight, AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.30),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'RECOMMENDED FOR YOU',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const Spacer(),
              const Text('✨', style: TextStyle(fontSize: 18)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            topActivity.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            topActivity.description,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '${topActivity.durationMinutes} min • Calming Breathwork',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => _openActivityModal(topActivity),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primaryDark,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Start Now', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActivityCard(
    ActivityItem activity,
    bool isDark, [
    ActivityGameStats? stats,
  ]) {
    IconData iconData;
    switch (activity.icon) {
      case 'self_improvement':
        iconData = Icons.self_improvement_rounded;
        break;
      case 'bubble_chart':
        iconData = Icons.bubble_chart_rounded;
        break;
      case 'cloud':
        iconData = Icons.cloud_outlined;
        break;
      case 'grid_view':
        iconData = Icons.grid_view_rounded;
        break;
      case 'extension':
        iconData = Icons.extension_rounded;
        break;
      case 'edit_note':
        iconData = Icons.edit_note_rounded;
        break;
      case 'psychology':
        iconData = Icons.psychology_rounded;
        break;
      case 'grid_on':
        iconData = Icons.grid_on_rounded;
        break;
      case 'view_quilt':
        iconData = Icons.view_quilt_rounded;
        break;
      case 'swap_horiz':
        iconData = Icons.swap_horiz_rounded;
        break;
      case 'lock_open':
        iconData = Icons.lock_open_rounded;
        break;
      case 'waves':
        iconData = Icons.waves_rounded;
        break;
      case 'theater_comedy':
        iconData = Icons.theater_comedy_rounded;
        break;
      case 'center_focus_strong':
        iconData = Icons.center_focus_strong_rounded;
        break;
      default:
        iconData = Icons.spa_rounded;
        break;
    }

    Color badgeColor;
    if (activity.category == 'calming' || activity.category == 'focus') {
      badgeColor = AppColors.primary;
    } else if (activity.category == 'games') {
      badgeColor = const Color(0xFF10B981);
    } else if (activity.category == 'creative') {
      badgeColor = const Color(0xFFEC4899);
    } else {
      badgeColor = const Color(0xFFF59E0B);
    }

    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    return InkWell(
      onTap: () => _openActivityModal(activity),
      borderRadius: BorderRadius.circular(20),
      child: IcyNeumorphicCard(
        padding: const EdgeInsets.all(14),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(iconData, size: 20, color: badgeColor),
                ),
                Text(
                  '${activity.durationMinutes}m',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: p.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: activity.isInteractiveModule
                          ? AppColors.primary.withValues(alpha: 0.12)
                          : const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      activity.practiceTypeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: activity.isInteractiveModule
                            ? (isDark
                                ? AppColors.primaryLight
                                : AppColors.primaryDark)
                            : const Color(0xFF059669),
                      ),
                    ),
                  ),
                ),
                if (stats != null && stats.sessionsPlayed > 0) ...[
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      stats.bestScore > 0
                          ? 'Best ${stats.bestScore}'
                          : '${stats.sessionsPlayed}x',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF10B981),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const Spacer(),
            Text(
              activity.title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              activity.description,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? AppColors.darkTextSecondary : const Color(0xFF6B7280),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReflectionArchivesSection(
    BuildContext context,
    IcyNeumorphicPalette p, {
    required int journalCount,
    required int reframeCount,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const IcySectionHeader(
          title: 'Personal Reflection Archives',
          subtitle: 'Revisit saved journals & balanced reframes under your account',
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 600;
            final journalsCard = _buildArchiveNavCard(
              key: const Key('practices_your_journals_card'),
              p: p,
              icon: Icons.menu_book_rounded,
              accent: const Color(0xFF3B82F6),
              title: 'Your Journals',
              subtitle: 'Revisit your thoughts and personal reflections.',
              count: journalCount,
              onTap: () => context.push('/journals'),
            );
            final reframesCard = _buildArchiveNavCard(
              key: const Key('practices_your_reframes_card'),
              p: p,
              icon: Icons.psychology_rounded,
              accent: const Color(0xFF0D9488),
              title: 'Your Reframes',
              subtitle: 'Explore your balanced perspectives.',
              count: reframeCount,
              onTap: () => context.push('/reframes'),
            );

            if (sideBySide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: journalsCard),
                  const SizedBox(width: 12),
                  Expanded(child: reframesCard),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                journalsCard,
                const SizedBox(height: 12),
                reframesCard,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildArchiveNavCard({
    required Key key,
    required IcyNeumorphicPalette p,
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required int count,
    required VoidCallback onTap,
  }) {
    return IcyNeumorphicCard(
      key: key,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      borderRadius: 22,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: 0.22),
                  accent.withValues(alpha: 0.10),
                ],
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: accent.withValues(alpha: 0.28)),
            ),
            child: Icon(icon, color: accent, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    IcyFrostBadge(
                      label: '$count saved',
                      color: accent,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 16,
            color: accent,
          ),
        ],
      ),
    );
  }

  void _showHistorySheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Consumer(
          builder: (context, ref, _) {
            final historyAsync = ref.watch(activityHistoryProvider);
            return Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Practice History',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  historyAsync.when(
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (err, _) => Text('Error loading history: $err'),
                    data: (records) {
                      if (records.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'No completed practices yet. Start one today!',
                              style: TextStyle(color: Color(0xFF6B7280)),
                            ),
                          ),
                        );
                      }
                      return Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: records.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final rec = records[index];
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.darkSurface : AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isDark ? AppColors.darkDivider : AppColors.divider,
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle_rounded,
                                      color: Color(0xFF10B981), size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          rec.activityTitle,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isDark
                                                ? AppColors.darkTextPrimary
                                                : const Color(0xFF24243A),
                                          ),
                                        ),
                                        Text(
                                          '${rec.durationSeconds ~/ 60}m ${rec.durationSeconds % 60}s • ${rec.userFeedback ?? "Completed"}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isDark
                                                ? AppColors.darkTextSecondary
                                                : const Color(0xFF6B7280),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
