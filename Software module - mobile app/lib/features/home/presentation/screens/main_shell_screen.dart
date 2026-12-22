import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/demo_banner.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../providers/app_providers.dart';
import '../../../authentication/domain/age_category.dart';
import '../../../authentication/presentation/screens/age_eligibility_screen.dart';
import '../../../authentication/presentation/screens/complete_profile_screen.dart';
import '../../../child_dashboard/domain/child_dashboard_providers.dart';
import '../../../child_dashboard/domain/child_l10n.dart';
import '../../../child_dashboard/presentation/theme/child_clay_theme.dart';
import '../../../senior_dashboard/presentation/theme/senior_colors.dart';
import '../../../senior_dashboard/presentation/theme/senior_text_styles.dart';

class MainShellScreen extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  static const double _compactNavBarHeight = 58.0;

  static const List<({IconData icon, IconData selectedIcon, String label})>
      _navItems = [
    (
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      label: 'Home',
    ),
    (
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome_rounded,
      label: 'Mindy',
    ),
    (
      icon: Icons.yard_outlined,
      selectedIcon: Icons.yard_rounded,
      label: 'Garden',
    ),
    (
      icon: Icons.extension_outlined,
      selectedIcon: Icons.extension_rounded,
      label: 'Practices',
    ),
    (
      icon: Icons.favorite_outline_rounded,
      selectedIcon: Icons.favorite_rounded,
      label: 'Vitals',
    ),
    (
      icon: Icons.insights_outlined,
      selectedIcon: Icons.insights_rounded,
      label: 'Insights',
    ),
    (
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: 'Profile',
    ),
  ];

  const MainShellScreen({
    super.key,
    required this.navigationShell,
  });

  void _onTap(BuildContext context, int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  List<Widget> _buildDestinations(IcyNeumorphicPalette p) {
    return _navItems
        .map(
          (item) => DefaultTextStyle.merge(
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            child: NavigationDestination(
              icon: Icon(item.icon, size: 20, color: p.textSecondary),
              selectedIcon: Icon(item.selectedIcon, color: p.accentBlue, size: 21),
              label: item.label,
            ),
          ),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final user = authState.value;
    final isDemoMode = ref.watch(demoModeProvider);
    final isChildMode = ref.watch(isChildDashboardActiveProvider);
    final isSeniorMode = ref.watch(isSeniorDashboardActiveProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = IcyNeumorphicPalette(isDark);
    final compact = MediaQuery.sizeOf(context).width < 360;
    final labelFontSize = compact ? 8.6 : 9.6;

    if (authState.isLoading) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: IcyNeumorphicBackdrop(
          child: IcyLoadingCard(
            message: 'Restoring your personalized wellness account...',
          ),
        ),
      );
    }

    if (user != null && user.needsProfileCompletion) {
      return const CompleteProfileScreen();
    }

    if (user != null &&
        ref.watch(userAgeCategoryProvider) == AgeCategory.ineligible) {
      return const AgeEligibilityScreen();
    }

    if (isSeniorMode) {
      final currentBranch = navigationShell.currentIndex;
      const seniorBranches = [0, 1, 3, 2, 6];
      const seniorItems = [
        (icon: Icons.home_rounded, label: 'Home', branch: 0),
        (icon: Icons.mic_none_rounded, label: 'Mindy', branch: 1),
        (icon: Icons.spa_outlined, label: 'Wellness', branch: 3),
        (icon: Icons.yard_outlined, label: 'Garden', branch: 2),
        (icon: Icons.person_outline_rounded, label: 'Profile', branch: 6),
      ];

      return Scaffold(
        backgroundColor: SeniorColors.mainBg,
        body: Stack(
          children: [
            Column(
              children: [
                if (isDemoMode)
                  SafeArea(
                    bottom: false,
                    child: DemoBanner(
                      onSettingsTap: () => context.go('/profile'),
                    ),
                  ),
                Expanded(child: navigationShell),
              ],
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: SeniorColors.whiteCard,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: SeniorColors.border, width: 1.4),
                        boxShadow: [
                          BoxShadow(
                            color: SeniorColors.primaryOrange.withOpacity(0.12),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          for (final item in seniorItems)
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _onTap(context, item.branch),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (currentBranch == item.branch ||
                                            (!seniorBranches.contains(currentBranch) &&
                                                item.branch == 0))
                                        ? SeniorColors.lightOrangeSurface
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        item.icon,
                                        size: 24,
                                        color: currentBranch == item.branch
                                            ? SeniorColors.primaryOrange
                                            : SeniorColors.secondaryText,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: SeniorTextStyles.label(
                                          11.5,
                                          color: currentBranch == item.branch
                                              ? SeniorColors.primaryOrange
                                              : SeniorColors.secondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (isChildMode) {
      final lang = ref.watch(mindyChatProvider).selectedLanguage;
      final l10n = ChildL10n(lang);
      final currentBranch = navigationShell.currentIndex;
      const childBranches = [0, 1, 2, 3, 6];
      final childItems = [
        (icon: Icons.home_rounded, label: l10n.navHome, branch: 0),
        (icon: Icons.smart_toy_rounded, label: l10n.navMindy, branch: 1),
        (icon: Icons.yard_rounded, label: l10n.navGarden, branch: 2),
        (icon: Icons.sports_esports_rounded, label: l10n.navActivities, branch: 3),
        (icon: Icons.person_rounded, label: l10n.navProfile, branch: 6),
      ];

      return Scaffold(
        backgroundColor: ChildClayColors.primaryBg,
        body: Stack(
          children: [
            Column(
              children: [
                if (isDemoMode)
                  SafeArea(
                    bottom: false,
                    child: DemoBanner(
                      onSettingsTap: () => context.go('/profile'),
                    ),
                  ),
                Expanded(child: navigationShell),
              ],
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: ChildClayColors.secondaryBg.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: ChildClayColors.outlineGlow.withOpacity(0.45),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: ChildClayColors.primaryBg.withOpacity(0.85),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          for (final item in childItems)
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _onTap(context, item.branch),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (currentBranch == item.branch ||
                                            (!childBranches.contains(currentBranch) &&
                                                item.branch == 0))
                                        ? ChildClayColors.primaryCta
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: currentBranch == item.branch
                                        ? [
                                            BoxShadow(
                                              color: ChildClayColors.neonPurple
                                                  .withOpacity(0.45),
                                              blurRadius: 14,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        item.icon,
                                        size: 22,
                                        color: currentBranch == item.branch
                                            ? ChildClayColors.whiteText
                                            : ChildClayColors.lavenderText,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: ChildClayText.label(
                                          11,
                                          color: currentBranch == item.branch
                                              ? ChildClayColors.whiteText
                                              : ChildClayColors.lavenderText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: Column(
        children: [
          if (isDemoMode)
            SafeArea(
              bottom: false,
              child: DemoBanner(
                onSettingsTap: () => context.go('/profile'),
              ),
            ),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.cardTop, p.cardBottom],
          ),
          border: Border(
            top: BorderSide(color: p.rimBorder, width: 1.2),
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withOpacity(0.45)
                  : const Color(0xFF9FB8D9).withOpacity(0.28),
              blurRadius: 20,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        // NavigationBar applies SafeArea once internally; preserve Scaffold's
        // modified MediaQuery padding instead of copying an outer MediaQuery.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.05,
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              height: _compactNavBarHeight,
              labelPadding: const EdgeInsets.only(top: 2),
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                final isSelected = states.contains(WidgetState.selected);
                return TextStyle(
                  fontSize: labelFontSize,
                  height: 1.15,
                  letterSpacing: compact ? -0.25 : -0.05,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? p.accentBlue : p.textSecondary,
                  overflow: TextOverflow.ellipsis,
                );
              }),
            ),
            child: NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: (index) => _onTap(context, index),
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              indicatorColor: p.accentBlue.withOpacity(isDark ? 0.24 : 0.14),
              elevation: 0,
              height: _compactNavBarHeight,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: _buildDestinations(p),
            ),
          ),
        ),
      ),
    );
  }
}
