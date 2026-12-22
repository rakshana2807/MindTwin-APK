import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';
import '../../../senior_dashboard/presentation/theme/senior_colors.dart';
import '../../../senior_dashboard/presentation/theme/senior_text_styles.dart';
import '../../../senior_dashboard/presentation/widgets/senior_widgets.dart';

/// Concept 07 – Warm Sunrise Senior Home Dashboard
class SeniorHomeScreen extends ConsumerWidget {
  const SeniorHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final moods = ref.watch(moodEntriesProvider);
    final lang = ref.watch(mindyChatProvider).selectedLanguage;
    final l10n = SeniorL10n(lang);

    final firstName = (user?.fullName.trim().isNotEmpty ?? false)
        ? user!.fullName.trim().split(' ').first
        : 'Friend';
    final latestMood = moods.isNotEmpty ? moods.first.mood : 'Bright';

    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Header matching Concept 07 PNG
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: () => context.go('/profile'),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: SeniorColors.lightOrangeSurface,
                            border: Border.all(
                              color: SeniorColors.secondaryBorder,
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.person_rounded,
                            size: 30,
                            color: SeniorColors.deepOrange,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Concept 07 · Warm Sunrise',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SeniorTextStyles.label(12),
                            ),
                            Text(
                              '${l10n.riseAndShine} $firstName ☀️',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: SeniorTextStyles.heading(22),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => context.push('/senior/language'),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: SeniorColors.lightOrangeSurface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: SeniorColors.border),
                          ),
                          child: Text(
                            l10n.shortLangCode,
                            style: SeniorTextStyles.label(
                              13,
                              color: SeniorColors.deepOrange,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SeniorIconButton(
                        icon: Icons.notifications_none_rounded,
                        tooltip: 'Notifications',
                        onTap: () => context.push('/senior/notifications'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Hero Sunrise Gradient Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          SeniorColors.gradientStart,
                          SeniorColors.gradientEnd,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: SeniorColors.primaryOrange.withOpacity(0.28),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.22),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Mindy Voice · Listening',
                                style: SeniorTextStyles.label(
                                  12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.wb_sunny_outlined,
                              color: Colors.white,
                              size: 24,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n.goodMorningTalk,
                          style: SeniorTextStyles.heading(
                            24,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: () => context.go('/mindy-chat'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: SeniorColors.deepOrange,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            icon: const Icon(Icons.mic_none_rounded, size: 22),
                            label: Text(
                              l10n.talkToMindy,
                              style: SeniorTextStyles.title(
                                16.5,
                                color: SeniorColors.deepOrange,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2-Column Video Check-in & Mood Cards
                  Row(
                    children: [
                      Expanded(
                        child: SeniorClayCard(
                          onTap: () => context.push('/video-checkin'),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.videocam_outlined,
                                color: SeniorColors.primaryOrange,
                                size: 26,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Video Check-in',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SeniorTextStyles.title(15.5),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Quick morning hello',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SeniorTextStyles.body(12.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SeniorClayCard(
                          onTap: () => context.push('/mood-checkin'),
                          backgroundColor: SeniorColors.lightOrangeSurface,
                          borderColor: SeniorColors.secondaryBorder,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.sentiment_satisfied_alt_rounded,
                                color: SeniorColors.darkOrange,
                                size: 26,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Mood: $latestMood',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SeniorTextStyles.title(15.5),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tip: Morning Gratitude',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SeniorTextStyles.body(12.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Morning Quote Card
                  SeniorClayCard(
                    onTap: () => context.push('/senior/notifications'),
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Morning Quote',
                                style: SeniorTextStyles.label(12.5),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '“Each sunrise brings a fresh, gentle beginning.”',
                                style: SeniorTextStyles.title(14.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'More →',
                          style: SeniorTextStyles.label(13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3x2 Quick Access Grid
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.05,
                    children: [
                      _SeniorGridItem(
                        icon: Icons.self_improvement_rounded,
                        label: 'Meditation',
                        onTap: () => context.push('/senior/meditation'),
                      ),
                      _SeniorGridItem(
                        icon: Icons.spa_outlined,
                        label: 'Activities',
                        onTap: () => context.go('/activities'),
                      ),
                      _SeniorGridItem(
                        icon: Icons.yard_outlined,
                        label: 'Garden',
                        onTap: () => context.go('/garden'),
                      ),
                      _SeniorGridItem(
                        icon: Icons.insights_rounded,
                        label: 'Insights',
                        onTap: () => context.go('/insights'),
                      ),
                      _SeniorGridItem(
                        icon: Icons.watch_outlined,
                        label: 'Sensors',
                        onTap: () => context.go('/wearable'),
                      ),
                      _SeniorGridItem(
                        icon: Icons.description_outlined,
                        label: 'Reports',
                        onTap: () => context.push('/senior/reports'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Family Support Banner
                  SeniorClayCard(
                    onTap: () => context.push('/senior/family'),
                    backgroundColor: SeniorColors.lightOrangeSurface,
                    borderColor: SeniorColors.secondaryBorder,
                    borderRadius: 999,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.family_restroom_rounded,
                          color: SeniorColors.deepOrange,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.familySupport,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SeniorTextStyles.title(15),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: SeniorColors.deepOrange,
                        ),
                      ],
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

class _SeniorGridItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SeniorGridItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SeniorClayCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      borderRadius: 20,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 26, color: SeniorColors.primaryOrange),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: SeniorTextStyles.title(13),
          ),
        ],
      ),
    );
  }
}
