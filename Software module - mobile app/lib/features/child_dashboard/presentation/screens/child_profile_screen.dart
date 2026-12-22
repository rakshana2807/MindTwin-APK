import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';
import '../../domain/child_dashboard_providers.dart';
import '../../domain/child_l10n.dart';
import '../theme/child_clay_theme.dart';

class ChildProfileScreen extends ConsumerWidget {
  const ChildProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final xp = ref.watch(userXpProvider);
    final prefs = ref.watch(childPreferencesProvider);
    final lang = ref.watch(mindyChatProvider).selectedLanguage;
    final l10n = ChildL10n(lang);

    final displayName = (user?.fullName.trim().isNotEmpty ?? false)
        ? user!.fullName.trim()
        : 'Star Explorer';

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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.navProfile,
                          style: ChildClayText.title(22),
                        ),
                      ),
                      ChildClayIconButton(
                        icon: Icons.edit_rounded,
                        tooltip: 'Edit Profile',
                        onTap: () => context.push('/edit-profile'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Explorer Identity Card
                  ChildClayCard(
                    backgroundColor: ChildClayColors.deepPurple,
                    borderColor: ChildClayColors.neonPurple.withOpacity(0.55),
                    child: Row(
                      children: [
                        const ChildAssetAvatar(
                          assetPath: 'assets/child/explorer_avatar.png',
                          size: 76,
                          borderRadius: 38,
                          borderColor: ChildClayColors.cyanAccent,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Level ${xp.levelInfo.level} Explorer',
                                style: ChildClayText.label(
                                  12,
                                  color: ChildClayColors.cyanAccent,
                                ),
                              ),
                              Text(
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ChildClayText.title(22),
                              ),
                              Text(
                                '${xp.totalXP} Star Dust • ${xp.dailyXP} Today',
                                style: ChildClayText.body(13.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Quick Links 2-Column Grid
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 2.25,
                    children: [
                      _QuickPillCard(
                        icon: Icons.emoji_events_rounded,
                        color: ChildClayColors.neonPink,
                        label: l10n.badges,
                        onTap: () => context.push('/child/achievements'),
                      ),
                      _QuickPillCard(
                        icon: Icons.calendar_month_rounded,
                        color: ChildClayColors.cyanAccent,
                        label: 'Calendar',
                        onTap: () => context.push('/child/mood-history'),
                      ),
                      _QuickPillCard(
                        icon: Icons.family_restroom_rounded,
                        color: ChildClayColors.neonPink,
                        label: l10n.myParents,
                        onTap: () => context.push('/child/my-parents'),
                      ),
                      _QuickPillCard(
                        icon: Icons.watch_rounded,
                        color: ChildClayColors.cyanAccent,
                        label: l10n.sensors,
                        onTap: () => context.push('/child/sensors'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Language Link
                  ChildClayCard(
                    onTap: () => context.push('/child/language'),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.translate_rounded,
                          color: ChildClayColors.cyanAccent,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${l10n.languageTitle} ($lang)',
                            style: ChildClayText.title(15.5),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: ChildClayColors.lavenderText,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Verified Age Group Indicator (non-bypassable)
                  ChildClayCard(
                    backgroundColor: ChildClayColors.deepPurple,
                    borderColor: ChildClayColors.neonPurple.withOpacity(0.5),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_user_rounded,
                          color: ChildClayColors.cyanAccent,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Child Explorer Mode (Ages 6–14)',
                            style: ChildClayText.title(15),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // App & Accessibility Settings
                  Text('App & Accessibility', style: ChildClayText.title(18)),
                  const SizedBox(height: 10),
                  _ClayToggleTile(
                    title: 'Playful Sounds',
                    subtitle: 'Soft chimes when you tap',
                    value: prefs.playfulSounds,
                    onChanged: (_) => ref
                        .read(childPreferencesProvider.notifier)
                        .toggleSounds(),
                  ),
                  const SizedBox(height: 10),
                  _ClayToggleTile(
                    title: 'Mindy Voice',
                    subtitle: 'Read messages out loud',
                    value: prefs.mindyVoiceAutoRead,
                    onChanged: (_) => ref
                        .read(childPreferencesProvider.notifier)
                        .toggleVoice(),
                  ),
                  const SizedBox(height: 10),
                  _ClayToggleTile(
                    title: 'Clear High-Contrast Labels',
                    subtitle: 'Extra crisp labels for easy reading',
                    value: prefs.highContrastLabels,
                    onChanged: (_) => ref
                        .read(childPreferencesProvider.notifier)
                        .toggleHighContrast(),
                  ),
                  const SizedBox(height: 20),

                  ChildClayButton(
                    label: 'Sign Out',
                    icon: Icons.logout_rounded,
                    primary: false,
                    onPressed: () async {
                      await ref.read(authStateProvider.notifier).logout();
                      if (context.mounted) context.go('/welcome');
                    },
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

class _QuickPillCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _QuickPillCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChildClayCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 20,
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ChildClayText.title(15),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClayToggleTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ClayToggleTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ChildClayCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: ChildClayText.body(
                    15.5,
                    color: ChildClayColors.whiteText,
                    weight: FontWeight.w700,
                  ),
                ),
                Text(subtitle, style: ChildClayText.label(12)),
              ],
            ),
          ),
          Switch(
            value: value,
            activeColor: ChildClayColors.cyanAccent,
            activeTrackColor: ChildClayColors.primaryCta,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
