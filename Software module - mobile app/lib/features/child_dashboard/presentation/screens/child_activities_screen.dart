import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';
import '../../../activities/domain/activity_models.dart';
import '../../../activities/presentation/widgets/activity_modal_sheet.dart';
import '../theme/child_clay_theme.dart';

class ChildActivitiesScreen extends ConsumerStatefulWidget {
  const ChildActivitiesScreen({super.key});

  @override
  ConsumerState<ChildActivitiesScreen> createState() =>
      _ChildActivitiesScreenState();
}

class _ChildActivitiesScreenState extends ConsumerState<ChildActivitiesScreen> {
  String _filter = 'all'; // 'all', 'games', 'wellness'

  void _openActivity(ActivityItem activity) {
    final history = ref.read(activityHistoryProvider).value ?? const [];
    final stats = ActivityGameStats.fromRecords(activity.id, history);
    final capReached = HealthyRewardPolicy.isDailyCapReached(history);
    final progress = ref.read(gameProgressProvider)[activity.id];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: ChildClayColors.secondaryBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) => Theme(
        data: ChildTheme.themeData,
        child: ActivityModalSheet(
          activity: activity,
          initialStats: stats,
          initialGameProgress: progress,
          onLevelUnlocked: (lvl) => ref
              .read(gameProgressProvider.notifier)
              .unlockLevel(activity.id, lvl),
          isDailyXpCapReached: capReached,
          onClose: () => Navigator.pop(modalCtx),
          onComplete: (record) async {
            await ref
                .read(activityHistoryProvider.notifier)
                .logCompletion(record);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final xp = ref.watch(userXpProvider);
    final history = ref.watch(activityHistoryProvider).value ?? const [];
    final items = activityCatalog.where((a) {
      if (_filter == 'games') return a.category == 'games';
      if (_filter == 'wellness') return a.category != 'games';
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ChildClayCard(
                    backgroundColor: ChildClayColors.deepPurple,
                    child: Row(
                      children: [
                        ChildAssetAvatar(
                          assetPath: _filter == 'games'
                              ? 'assets/child/games_hero.png'
                              : 'assets/child/activities_hero.png',
                          size: 56,
                          borderRadius: 18,
                          borderColor: ChildClayColors.neonPink,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Fun Activities & Games',
                                style: ChildClayText.title(18),
                              ),
                              Text(
                                '${xp.dailyXP} Star Dust Today • Play & Grow!',
                                style: ChildClayText.label(
                                  12,
                                  color: ChildClayColors.cyanAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ChildClayIconButton(
                          icon: Icons.self_improvement_rounded,
                          tooltip: 'Calm & Breathe',
                          iconColor: ChildClayColors.cyanAccent,
                          onTap: () => context.push('/child/meditation'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Filter Pills
                  Row(
                    children: [
                      for (final tab in const [
                        (id: 'all', label: 'All (14)'),
                        (id: 'games', label: 'Mini Games'),
                        (id: 'wellness', label: 'Wellness'),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: GestureDetector(
                              onTap: () => setState(() => _filter = tab.id),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _filter == tab.id
                                      ? ChildClayColors.primaryCta
                                      : ChildClayColors.cardBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _filter == tab.id
                                        ? ChildClayColors.cyanAccent
                                        : ChildClayColors.outlineGlow
                                            .withOpacity(0.35),
                                  ),
                                ),
                                child: Text(
                                  tab.label,
                                  textAlign: TextAlign.center,
                                  style: ChildClayText.label(
                                    12.5,
                                    color: _filter == tab.id
                                        ? ChildClayColors.whiteText
                                        : ChildClayColors.lavenderText,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Expanded(
                    child: GridView.builder(
                      itemCount: items.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.96,
                      ),
                      itemBuilder: (context, index) {
                        final act = items[index];
                        final isGame = act.category == 'games';
                        final stats =
                            ActivityGameStats.fromRecords(act.id, history);
                        return ChildClayCard(
                          padding: const EdgeInsets.all(14),
                          borderRadius: 22,
                          onTap: () => _openActivity(act),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: ChildClayColors.deepPurple,
                                    child: Icon(
                                      isGame
                                          ? Icons.sports_esports_rounded
                                          : Icons.spa_rounded,
                                      color: isGame
                                          ? ChildClayColors.neonPink
                                          : ChildClayColors.cyanAccent,
                                      size: 20,
                                    ),
                                  ),
                                  if (stats.bestScore > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ChildClayColors.deepPurple,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'Best ${stats.bestScore}',
                                        style: ChildClayText.label(
                                          10.5,
                                          color: ChildClayColors.cyanAccent,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    act.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: ChildClayText.title(14.5),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${act.durationMinutes} min',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ChildClayText.label(
                                      11.5,
                                      color: ChildClayColors.lavenderText,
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
