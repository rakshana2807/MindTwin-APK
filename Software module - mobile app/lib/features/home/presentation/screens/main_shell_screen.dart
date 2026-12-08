import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/demo_banner.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../providers/app_providers.dart';
import '../../../authentication/presentation/screens/complete_profile_screen.dart';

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
