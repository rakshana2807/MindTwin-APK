import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';
import '../../domain/child_l10n.dart';
import '../theme/child_clay_theme.dart';

class ChildHomeScreen extends ConsumerStatefulWidget {
  const ChildHomeScreen({super.key});

  @override
  ConsumerState<ChildHomeScreen> createState() => _ChildHomeScreenState();
}

class _ChildHomeScreenState extends ConsumerState<ChildHomeScreen> {
  String? _selectedQuickMood;
  String? _quickFeedback;
  bool _savingMood = false;

  static const _quickMoods = [
    (label: 'Happy', emoji: '😄', feedback: 'Yay! +10 Star Dust ✨'),
    (label: 'Calm', emoji: '😌', feedback: 'Peaceful vibes! 🌊'),
    (label: 'Okay', emoji: '🙂', feedback: 'Thanks for sharing! 💜'),
    (label: 'Sad', emoji: '😢', feedback: 'Mindy sends a big hug 🤗'),
    (label: 'Worried', emoji: '😟', feedback: 'Let’s breathe together 🌟'),
  ];

  Future<void> _onQuickMoodTap(String mood, String feedback) async {
    if (_savingMood) return;
    setState(() {
      _selectedQuickMood = mood;
      _quickFeedback = feedback;
      _savingMood = true;
    });
    try {
      final stress = (mood == 'Worried' || mood == 'Sad') ? 6 : 3;
      await ref.read(moodEntriesProvider.notifier).addMood(
            mood: mood,
            stressLevel: stress,
            notes: 'Quick Child Explorer check-in',
            tags: [mood, 'child_quick_checkin'],
          );
    } catch (_) {
      // Keep UI responsive even if offline sync is queued
    } finally {
      if (mounted) setState(() => _savingMood = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final xpSummary = ref.watch(userXpProvider);
    final moods = ref.watch(moodEntriesProvider);
    final garden = ref.watch(gardenStateProvider).value;
    final lang = ref.watch(mindyChatProvider).selectedLanguage;
    final l10n = ChildL10n(lang);

    final firstName = (user?.fullName.trim().isNotEmpty ?? false)
        ? user!.fullName.trim().split(' ').first
        : 'Explorer';

    final today = DateTime.now();
    final todayCheckins = moods
        .where((m) =>
            m.timestamp.year == today.year &&
            m.timestamp.month == today.month &&
            m.timestamp.day == today.day)
        .length;
    final bloomPct = garden != null
        ? ((garden.plants.isEmpty
                ? 0.5
                : ((xpSummary.levelInfo.progressPercent / 100.0) * 0.75 + 0.25))
            .clamp(0.15, 1.0))
        : 0.5;

    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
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
                  // Header
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => context.go('/profile'),
                        child: const ChildAssetAvatar(
                          assetPath: 'assets/child/explorer_avatar.png',
                          size: 50,
                          borderRadius: 25,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Level ${xpSummary.levelInfo.level} Star Explorer',
                              style: ChildClayText.label(
                                12.5,
                                color: ChildClayColors.cyanAccent,
                              ),
                            ),
                            Text(
                              '${l10n.greetingPrefix} $firstName! 👋',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ChildClayText.display(24),
                            ),
                          ],
                        ),
                      ),
                      ChildClayIconButton(
                        icon: Icons.notifications_rounded,
                        tooltip: l10n.notifications,
                        showBadge: true,
                        onTap: () => context.push('/child/notifications'),
                      ),
                      const SizedBox(width: 8),
                      ChildClayIconButton(
                        icon: Icons.auto_awesome_rounded,
                        tooltip: l10n.navMindy,
                        iconColor: ChildClayColors.cyanAccent,
                        backgroundColor: ChildClayColors.deepPurple,
                        onTap: () => context.go('/mindy-chat'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Mindy Welcome Hero Card
                  ChildClayCard(
                    glow: true,
                    borderRadius: 28,
                    borderColor: ChildClayColors.neonPurple.withOpacity(0.5),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        ChildClayColors.deepPurple,
                        ChildClayColors.cardBg,
                        ChildClayColors.secondaryBg,
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const ChildAssetAvatar(
                              assetPath: 'assets/child/mindy_hero.png',
                              size: 76,
                              borderRadius: 22,
                              borderColor: ChildClayColors.cyanAccent,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 15,
                                        color: ChildClayColors.cyanAccent,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Mindy AI Friend',
                                        style: ChildClayText.label(
                                          12,
                                          color: ChildClayColors.cyanAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.howAreYouFeeling,
                                    style: ChildClayText.title(19),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.shareMoodSubtitle,
                                    style: ChildClayText.body(13.5),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ChildClayButton(
                                label: l10n.letsCheckIn,
                                primary: true,
                                onPressed: () => context.push('/mood-checkin'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ChildClayButton(
                                label: l10n.videoMood,
                                icon: Icons.videocam_rounded,
                                primary: false,
                                onPressed: () => context.push('/video-checkin'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Quick Mood Selector
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.pickYourMood,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ChildClayText.title(18),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _quickFeedback ?? l10n.tapEmoji,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ChildClayText.label(
                            12,
                            color: ChildClayColors.cyanAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final item in _quickMoods)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: ChildClayCard(
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 2,
                              ),
                              borderRadius: 18,
                              backgroundColor: _selectedQuickMood == item.label
                                  ? ChildClayColors.primaryCta
                                  : ChildClayColors.cardBg,
                              borderColor: _selectedQuickMood == item.label
                                  ? ChildClayColors.cyanAccent
                                  : ChildClayColors.outlineGlow.withOpacity(0.35),
                              onTap: () =>
                                  _onQuickMoodTap(item.label, item.feedback),
                              child: Column(
                                children: [
                                  Text(
                                    item.emoji,
                                    style: const TextStyle(fontSize: 24),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ChildClayText.label(11.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Today's Adventure Progress
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.todaysAdventure,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ChildClayText.title(18),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: GestureDetector(
                          onTap: () => context.push('/child/achievements'),
                          child: Text(
                            '${xpSummary.totalXP} XP • ${l10n.badges}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ChildClayText.label(
                              13.5,
                              color: ChildClayColors.cyanAccent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ChildClayCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.favorite_rounded,
                                  size: 19,
                                  color: ChildClayColors.neonPink,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Mood Check-in',
                                  style: ChildClayText.label(
                                    14,
                                    color: ChildClayColors.whiteText,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              todayCheckins > 0
                                  ? '$todayCheckins Done ✨'
                                  : '0 / 1 Ready',
                              style: ChildClayText.label(
                                12.5,
                                color: ChildClayColors.cyanAccent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: todayCheckins > 0 ? 1.0 : 0.2,
                            minHeight: 10,
                            backgroundColor: ChildClayColors.secondaryBg,
                            valueColor: const AlwaysStoppedAnimation(
                              ChildClayColors.cyanAccent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.yard_rounded,
                                  size: 19,
                                  color: ChildClayColors.cyanAccent,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Garden Growth',
                                  style: ChildClayText.label(
                                    14,
                                    color: ChildClayColors.whiteText,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '${(bloomPct * 100).round()}% Bloom',
                              style: ChildClayText.label(12.5),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: bloomPct,
                            minHeight: 10,
                            backgroundColor: ChildClayColors.secondaryBg,
                            valueColor: const AlwaysStoppedAnimation(
                              ChildClayColors.neonPink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Explore MindTwin 2-Column Grid
                  Text(l10n.exploreMindTwin, style: ChildClayText.title(18)),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.08,
                    children: [
                      _ExploreTile(
                        icon: Icons.smart_toy_rounded,
                        accent: ChildClayColors.cyanAccent,
                        title: 'Talk to Mindy',
                        subtitle: 'Chat & ask questions',
                        onTap: () => context.go('/mindy-chat'),
                      ),
                      _ExploreTile(
                        icon: Icons.yard_rounded,
                        accent: ChildClayColors.neonPink,
                        title: 'Magic Garden',
                        subtitle: 'Water glowing plants',
                        onTap: () => context.go('/garden'),
                      ),
                      _ExploreTile(
                        icon: Icons.palette_rounded,
                        accent: ChildClayColors.neonPurple,
                        title: 'Fun Activities',
                        subtitle: 'Draw, journal & play',
                        onTap: () => context.go('/activities'),
                      ),
                      _ExploreTile(
                        icon: Icons.self_improvement_rounded,
                        accent: ChildClayColors.cyanAccent,
                        title: 'Calm & Breathe',
                        subtitle: 'Cozy cloud breathing',
                        onTap: () => context.push('/child/meditation'),
                      ),
                      _ExploreTile(
                        icon: Icons.calendar_month_rounded,
                        accent: ChildClayColors.cyanAccent,
                        title: 'Mood & Reports',
                        subtitle: 'Calendar & PDF',
                        onTap: () => context.push('/child/mood-history'),
                      ),
                      _ExploreTile(
                        icon: Icons.family_restroom_rounded,
                        accent: ChildClayColors.neonPink,
                        title: l10n.myParents,
                        subtitle: 'Trusted family support',
                        onTap: () => context.push('/child/my-parents'),
                      ),
                      _ExploreTile(
                        icon: Icons.watch_rounded,
                        accent: ChildClayColors.cyanAccent,
                        title: l10n.sensors,
                        subtitle: 'Explorer band status',
                        onTap: () => context.push('/child/sensors'),
                      ),
                      _ExploreTile(
                        icon: Icons.face_retouching_natural_rounded,
                        accent: ChildClayColors.neonPurple,
                        title: 'Digital Twin',
                        subtitle: 'Your 3D buddy',
                        onTap: () => context.push('/digital-twin-details'),
                      ),
                    ],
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

class _ExploreTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ExploreTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChildClayCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: ChildClayColors.deepPurple,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withOpacity(0.45)),
            ),
            child: Icon(icon, color: accent, size: 24),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ChildClayText.title(15.5),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ChildClayText.label(11.5),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
