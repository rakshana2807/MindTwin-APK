import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mindtwin_ai/core/constants/app_colors.dart';
import 'package:mindtwin_ai/core/utils/date_formatter.dart';
import 'package:mindtwin_ai/core/widgets/icy_neumorphic_surface.dart';
import 'package:mindtwin_ai/features/digital_twin/domain/digital_twin_model.dart';
import 'package:mindtwin_ai/features/digital_twin/presentation/widgets/twin_avatar_portrait.dart';
import 'package:mindtwin_ai/features/gamification/domain/gamification_models.dart';
import 'package:mindtwin_ai/features/gamification/presentation/widgets/daily_quests_card.dart';
import 'package:mindtwin_ai/features/gamification/presentation/widgets/digital_twin_avatar_card.dart';
import 'package:mindtwin_ai/features/gamification/presentation/widgets/weekly_progress_widget.dart';
import 'package:mindtwin_ai/features/gamification/presentation/widgets/wellbeing_indicator_widget.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/services/firebase/firestore_service.dart';
import '../../../authentication/domain/age_category.dart';
import '../../../authentication/presentation/screens/age_eligibility_screen.dart';
import '../../../child_dashboard/domain/child_dashboard_providers.dart';
import '../../../child_dashboard/presentation/screens/child_home_screen.dart';
import 'senior_home_screen.dart';
import '../widgets/digital_garden_preview_card.dart';
import '../widgets/mindy_cta_card.dart';
import '../widgets/mood_checkin_quick_card.dart';
import '../widgets/personalized_activity_summary_card.dart';
import '../widgets/recent_activity_list.dart';
import '../widgets/recommended_activities_card.dart';
import '../widgets/video_checkin_dashboard_card.dart';
import '../widgets/wellness_overview_card.dart';

export 'package:mindtwin_ai/providers/app_providers.dart'
    show characterPreferenceProvider, userXpProvider;

class HomeDashboardScreen extends ConsumerWidget {
  const HomeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authStateProvider);
    final user = authAsync.valueOrNull;
    final twinAsync = ref.watch(digitalTwinProvider);
    final charPref = ref.watch(characterPreferenceProvider);
    final moods = ref.watch(moodEntriesProvider);
    final activitiesAsync = ref.watch(activityHistoryProvider);
    final gardenAsync = ref.watch(gardenStateProvider);
    final xpSummary = ref.watch(userXpProvider);
    final cloudSyncError = ref.watch(cloudSyncErrorProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Wait cleanly while user profile or initial account data is restoring so
    // previous-user or mock demo values never flash on login / account switch.
    final isRestoringInitialWorkspace = authAsync.isLoading ||
        (user != null &&
            !user.isDemoMode &&
            ((gardenAsync.isLoading && !gardenAsync.hasValue) ||
                (activitiesAsync.isLoading && !activitiesAsync.hasValue) ||
                (twinAsync.isLoading && !twinAsync.hasValue)));

    if (isRestoringInitialWorkspace) {
      return Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.background,
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 16),
              Text(
                'Loading your personalized wellness space...',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (user == null) {
      return Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline_rounded,
                    size: 42, color: AppColors.primary),
                const SizedBox(height: 12),
                const Text(
                  'Please sign in to view your personal MindTwin dashboard.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => context.go('/welcome'),
                  child: const Text('Go to Sign In'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final ageCategory = ref.watch(userAgeCategoryProvider);
    if (ageCategory == AgeCategory.ineligible) {
      return const AgeEligibilityScreen();
    }
    if (ageCategory == AgeCategory.child) {
      return const ChildHomeScreen();
    }
    if (ageCategory == AgeCategory.senior) {
      return const SeniorHomeScreen();
    }

    // Never fall back to DemoBaseline for real users; only show neutral zero
    // baseline if twin computation failed with an error.
    final twinModel = twinAsync.value ??
        (user.isDemoMode
            ? DigitalTwinModel.demoModel(user.id)
            : DigitalTwinModel(
                userId: user.id,
                syncStatus: 'Cloud Synced',
                lastSyncTime: DateTime.now(),
                baselineStatus: 'Log a mood check-in to calibrate',
                resilienceIndex: 0.55,
                recoveryBalance: 0.55,
                autonomicStability: 0.65,
                circadianPhase: 'Active Daylight',
                wellnessInsights: const [],
                parameterTrends: const {},
                isDemo: false,
                wellbeingScore: 60.0,
                wellbeingLabel: 'Awaiting Check-in',
                consistencyScore: 0.0,
                consistencyLabel: 'Starting Journey',
                currentEmotionalState: 'Neutral',
                emotionalTrend: 'Calibrating Baseline',
                checkinStreak: 0,
                weeklyCompletionCount: 0,
                totalCheckIns: 0,
                stressLevel: 0.35,
              ));

    final activities = activitiesAsync.value ?? const [];
    final garden = gardenAsync.value;
    final greeting = DateFormatter.getGreeting();
    final firstName = user.fullName.trim().isNotEmpty
        ? user.fullName.trim().split(' ').first
        : 'Friend';

    final now = DateTime.now();
    bool isSameDay(DateTime dt) =>
        dt.year == now.year && dt.month == now.month && dt.day == now.day;

    final checkedInToday = moods.any((m) => isSameDay(m.timestamp));
    final activityDoneToday = activities.any((a) => isSameDay(a.completedAt));
    final todayKey = now.toIso8601String().substring(0, 10);
    final gardenTendedToday = garden?.lastCareDate == todayKey;

    final p = IcyNeumorphicPalette(isDark);
    final visualState =
        computeEvolutionStage(twinModel.totalCheckIns, twinModel.wellbeingScore);
    final levelInfo = xpSummary.levelInfo;

    final quests = [
      DailyQuest(
        id: 'q1',
        title: 'Daily Mindful Pause',
        description: 'Log today\'s self-reported mood reflection.',
        xpReward: 10,
        icon: 'edit_note',
        isCompleted: checkedInToday,
        category: 'checkin',
      ),
      DailyQuest(
        id: 'q2',
        title: 'Practice Mindfulness',
        description: 'Complete Calm Flow, Focus & Meditation, or another practice.',
        xpReward: 50,
        icon: 'spa',
        isCompleted: activityDoneToday,
        category: 'activity',
      ),
      DailyQuest(
        id: 'q3',
        title: 'Quiet Presence',
        description: 'Tend to a plant in your Digital Garden today.',
        xpReward: 10,
        icon: 'yard',
        isCompleted: gardenTendedToday,
        category: 'reflection',
      ),
    ];
    final questsCompleted = quests.where((q) => q.isCompleted).length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () async {
              await FirestoreService.restoreUserWorkspace(user.id);
              ref.read(cloudSyncErrorProvider.notifier).state =
                  FirestoreService.lastCloudError;
              await ref.read(digitalTwinProvider.notifier).refresh();
              await ref.read(moodEntriesProvider.notifier).loadMoods();
              await ref.read(activityHistoryProvider.notifier).loadHistory();
              await ref.read(gardenStateProvider.notifier).loadGarden();
            },
            color: p.accentBlue,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 88),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                if (cloudSyncError != null ||
                    gardenAsync.hasError ||
                    twinAsync.hasError)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.warningOrange.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.warningOrange.withOpacity(0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_off_rounded,
                            size: 18, color: Color(0xFFB45309)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            cloudSyncError ??
                                'Cloud sync unavailable; displaying cached data for ${user.fullName}.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await FirestoreService.restoreUserWorkspace(
                                user.id);
                            ref.read(cloudSyncErrorProvider.notifier).state =
                                FirestoreService.lastCloudError;
                            ref.invalidate(gardenStateProvider);
                            ref.invalidate(activityHistoryProvider);
                            ref.invalidate(digitalTwinProvider);
                          },
                          child: const Text(
                            'Retry',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Top Header: Personalized User Greeting, Avatar, Stage, Streak & Prominent XP
                IcyNeumorphicCard(
                  borderRadius: 26,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                InkWell(
                                  onTap: () =>
                                      context.push('/digital-twin-details'),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: p.accentBlue.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: p.accentBlue,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            'Stage ${visualState.stage}: ${visualState.stageName}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: p.accentBlue,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (twinModel.checkinStreak > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                            Icons.local_fire_department_rounded,
                                            size: 13,
                                            color: Color(0xFFD97706)),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${twinModel.checkinStreak}d Streak',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFFD97706),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => context.go('/wearable'),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.darkSurface
                                    : const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Sensors',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? AppColors.darkTextPrimary
                                          : const Color(0xFF4B5563),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 13,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : const Color(0xFF4B5563),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // User Profile Identity Row (Twin Portrait + Name + Calculated Age)
                      Row(
                        children: [
                          TwinAvatarPortrait(
                            appearance: charPref,
                            size: 48,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$greeting, $firstName',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : const Color(0xFF24243A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Age ${user.age} • ${user.gender?.twinLabel ?? 'MindTwin Member'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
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
                      const SizedBox(height: 14),

                      // Prominent Single-Source XP & Level Progression Strip
                      Container(
                        key: const Key('dashboard_xp_card'),
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: p.inputFill,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: p.inputBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  key: const Key('dashboard_xp_badge'),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '✨ ${xpSummary.totalXP} XP',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Level ${levelInfo.level} • ${levelInfo.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: p.accentBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: levelInfo.progressPercent / 100.0,
                                minHeight: 7,
                                backgroundColor: isDark
                                    ? AppColors.darkDivider
                                    : const Color(0xFFE5E7EB),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                    AppColors.primary),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: 10,
                              runSpacing: 4,
                              children: [
                                Text(
                                  xpSummary.isMaxLevel
                                      ? 'Max Level Reached!'
                                      : '${levelInfo.xpToNextLevel} XP to Level ${xpSummary.nextLevelNumber}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  '+${xpSummary.dailyXP} XP today • $questsCompleted/${quests.length} daily goals',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 1. Mood Check-in Quick Card
                const MoodCheckinQuickCard(),
                const SizedBox(height: 16),

                // 1B. Video Check-in Card
                const VideoCheckinDashboardCard(),
                const SizedBox(height: 16),

                // 2. Recent Mood & Stress History (User-Scoped)
                const RecentActivityList(),
                const SizedBox(height: 16),

                // 3. Recommended Practices Card
                const RecommendedActivitiesCard(),
                const SizedBox(height: 16),

                // 4. Completed Activities, Mini-Game Scores & Achievements
                const PersonalizedActivitySummaryCard(),
                const SizedBox(height: 16),

                // 5. Digital Garden Quick Sanctuary Card (Dynamic Garden XP & Plants)
                const DigitalGardenPreviewCard(),
                const SizedBox(height: 16),

                // 6. Biometric & Vital Sensors Overview
                const WellnessOverviewCard(),
                const SizedBox(height: 16),

                // 7. Living Evolving Digital Twin Card (Gender-Locked Portrait)
                DigitalTwinAvatarCard(
                  visualState: visualState,
                  levelInfo: levelInfo,
                  checkinsCount: twinModel.totalCheckIns,
                  characterPreference: charPref,
                  wellbeingScore: twinModel.wellbeingScore,
                  onOpenProfile: () => context.push('/digital-twin-details'),
                ),
                const SizedBox(height: 16),

                // 8. Daily Wellness Intentions / Quests Card
                DailyQuestsCard(
                  quests: quests,
                  onNavigateToCategory: (cat) {
                    if (cat == 'checkin') context.push('/mood-checkin');
                    if (cat == 'activity') context.go('/activities');
                    if (cat == 'reflection') context.go('/garden');
                  },
                ),
                const SizedBox(height: 16),

                // 9. Wellbeing Indicator Circular Index Gauge
                WellbeingIndicatorWidget(twin: twinModel),
                const SizedBox(height: 16),

                // 10. Weekly Progress 7-day Bar Chart
                WeeklyProgressWidget(
                  twin: twinModel,
                  moods: moods,
                  onNavigateToInsights: () => context.go('/insights'),
                ),
                const SizedBox(height: 16),

                // 11. Mindy AI CTA Support Card
                const MindyCtaCard(),
                const SizedBox(height: 36),
              ],
            ),
                ),
              ),
          ),
        ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/mindy-chat'),
        backgroundColor: p.accentBlue,
        foregroundColor: Colors.white,
        elevation: 6,
        icon: const Icon(Icons.auto_awesome_rounded),
        label: const Text('Mindy AI',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}
