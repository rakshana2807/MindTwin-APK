import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../providers/app_providers.dart';
import '../../../../services/api/api_client.dart';
import '../../../../services/api/fastapi_digital_twin_service.dart';
import '../../../../services/notifications/notification_service.dart';
import '../../../digital_twin/presentation/widgets/twin_3d_viewer_widget.dart';
import '../../../digital_twin/presentation/widgets/twin_avatar_portrait.dart';
import '../../../gamification/domain/gamification_models.dart';
import '../../../child_dashboard/domain/child_dashboard_providers.dart';
import '../../../child_dashboard/presentation/screens/child_profile_screen.dart';
import '../../../senior_dashboard/presentation/screens/senior_more_screens.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _notifications = false;
  List<WellnessReminder> _reminders = const [];
  bool _showReminderDetails = false;
  String? _apiBaseUrl;

  @override
  void initState() {
    super.initState();
    _loadNotificationPref();
    _loadApiBaseUrl();
  }

  void _loadNotificationPref() async {
    final enabled = await NotificationService.areNotificationsEnabled();
    final reminders = await NotificationService.getReminders();
    if (mounted) {
      setState(() {
        _notifications = enabled;
        _reminders = reminders;
      });
    }
  }

  void _loadApiBaseUrl() async {
    final url = await ref.read(apiClientProvider).getBaseUrl();
    if (mounted) {
      setState(() => _apiBaseUrl = url);
    }
  }

  void _showApiConfigDialog() async {
    final apiClient = ref.read(apiClientProvider);
    final currentUrl = await apiClient.getBaseUrl();
    if (!mounted) return;

    final ctrl = TextEditingController(text: currentUrl);
    String? errorText;
    bool isTesting = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('FastAPI Backend URL'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Specify your MindTwin FastAPI host:\n'
                '• Emulator: http://10.0.2.2:8000\n'
                '• Physical USB (adb reverse): http://127.0.0.1:8000\n'
                '• HTTPS / Deployed host: https://api.mindtwin.ai',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: ctrl,
                label: 'Base URL',
                hint: ApiClient.platformDefaultBaseUrl,
                keyboardType: TextInputType.url,
              ),
              if (errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorText!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.errorRed,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: isTesting
                  ? null
                  : () async {
                      await apiClient.resetBaseUrl();
                      final def = await apiClient.getBaseUrl();
                      ctrl.text = def;
                      setDialogState(() => errorText = null);
                    },
              child: const Text('Reset'),
            ),
            TextButton(
              onPressed: isTesting ? null : () => ctx.pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: isTesting
                  ? null
                  : () async {
                      setDialogState(() {
                        isTesting = true;
                        errorText = null;
                      });
                      try {
                        final savedUrl = await apiClient.setBaseUrl(ctrl.text);
                        final health = await FastApiDigitalTwinService(
                          apiClient: apiClient,
                        ).checkBackendHealth();

                        if (mounted) {
                          setState(() => _apiBaseUrl = savedUrl);
                          ref.read(digitalTwinProvider.notifier).refresh();
                        }

                        if (ctx.mounted) ctx.pop();

                        if (mounted) {
                          final statusText = health != null
                              ? 'Saved $savedUrl • Backend healthy (${health['ai_model'] ?? 'Active'})'
                              : 'Saved $savedUrl • Backend unreachable (offline fallback active)';
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(statusText),
                              backgroundColor: health != null
                                  ? const Color(0xFF10B981)
                                  : null,
                            ),
                          );
                        }
                      } on FormatException catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            isTesting = false;
                            errorText = e.message;
                          });
                        }
                      }
                    },
              child: isTesting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  void _showGeminiConfigDialog() async {
    final chatRepo = ref.read(mindyChatRepositoryProvider);
    final currentKey = await chatRepo.getApiKey();
    final ctrl = TextEditingController(text: currentKey ?? '');

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Developer Gemini API Key'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Developer override only: Enter a personal Google AI Studio Gemini API Key for local testing when no authenticated backend is active.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            CustomTextField(
              controller: ctrl,
              label: 'API Key',
              hint: 'AIzaSy...',
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => ctx.pop(), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              await chatRepo.setApiKey(ctrl.text.trim());
              if (ctx.mounted) ctx.pop();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Gemini API configuration saved.'),
                  ),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out?'),
        content: const Text(
          'Your personal MindTwin AI profile, check-ins, and Digital Garden data stay saved on your account until you sign back in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirm_logout_btn'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(authStateProvider.notifier).logout();
              if (mounted) {
                context.go('/welcome');
              }
            },
            child: const Text(
              'Sign Out',
              style: TextStyle(
                color: AppColors.errorRed,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAccount() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account?'),
        content: const Text(
          'All your personal records, mood check-ins, sensor history, and Digital Twin baseline data will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(authStateProvider.notifier).deleteAccount();
              if (mounted) context.go('/welcome');
            },
            child: const Text(
              'Delete Forever',
              style: TextStyle(color: AppColors.errorRed),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, IcyNeumorphicPalette p) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
          color: p.textPrimary,
        ),
      ),
    );
  }

  Widget _buildFrostPill({
    required String label,
    required IcyNeumorphicPalette p,
    IconData? icon,
    Color? textColor,
    Color? fillColor,
  }) {
    final fg = textColor ?? p.accentBlue;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: fillColor ?? fg.withOpacity(p.isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withOpacity(p.isDark ? 0.28 : 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatTile({
    required String label,
    required String value,
    required IconData icon,
    required IcyNeumorphicPalette p,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.inputFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.inputBorder, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: p.accentBlue),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: p.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              height: 1.25,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(isChildDashboardActiveProvider)) {
      return const ChildProfileScreen();
    }
    if (ref.watch(isSeniorDashboardActiveProvider)) {
      return const SeniorProfileScreen();
    }
    final user = ref.watch(authStateProvider).value;
    final charPref = ref.watch(characterPreferenceProvider);
    final xpSummary = ref.watch(userXpProvider);
    final twinModel = ref.watch(digitalTwinProvider).valueOrNull;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDemoMode = ref.watch(demoModeProvider);
    final themeNotifier = ref.read(themeModeProvider.notifier);
    final wearable = ref.watch(wearableProvider);
    final p = IcyNeumorphicPalette(isDark);

    final visualState = computeEvolutionStage(
      twinModel?.totalCheckIns ?? 0,
      twinModel?.wellbeingScore ?? 60.0,
    );
    final screenSize = MediaQuery.sizeOf(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final compactWidth = screenSize.width < 360;
    final twinViewportHeight = (screenSize.height * 0.34).clamp(252.0, 320.0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              compactWidth ? 14 : 20,
              14,
              compactWidth ? 14 : 20,
              bottomInset + 40,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header row
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.navProfile,
                                  style: TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Account, 3D Digital Twin & Preferences',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          _buildFrostPill(
                            label: isDemoMode ? 'Demo Active' : 'Private Sync',
                            icon: isDemoMode
                                ? Icons.science_outlined
                                : Icons.verified_user_outlined,
                            p: p,
                            textColor: isDemoMode
                                ? const Color(0xFFD97706)
                                : p.accentBlue,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 1. User Profile Header Card (responsive non-clipping layout)
                    IcyNeumorphicCard(
                      key: const Key('profile_header_card'),
                      borderRadius: 28,
                      padding: EdgeInsets.all(compactWidth ? 16 : 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      p.accentBlueLight.withOpacity(0.45),
                                      p.cardBottom,
                                    ],
                                  ),
                                  boxShadow: p.softOrbShadows,
                                ),
                                child: TwinAvatarPortrait(
                                  appearance: charPref,
                                  size: compactWidth ? 56 : 64,
                                  auraColor: p.accentBlue,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user?.fullName ?? 'MindTwin User',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: compactWidth ? 17 : 19,
                                        fontWeight: FontWeight.w800,
                                        height: 1.2,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    if ((user?.email ?? '').isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        user!.email,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          height: 1.25,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              IcyNeumorphicIconOrb(
                                key: const Key('profile_edit_btn'),
                                icon: Icons.edit_outlined,
                                size: 40,
                                iconSize: 19,
                                tooltip: 'Edit Profile',
                                onTap: () => context.push('/edit-profile'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildFrostPill(
                                label:
                                    'Age ${user?.age ?? '--'} • ${user?.preferredLanguage ?? "English"}',
                                icon: Icons.badge_outlined,
                                p: p,
                              ),
                              if (user?.gender != null)
                                _buildFrostPill(
                                  label: user!.gender!.twinLabel,
                                  icon: Icons.accessibility_new_rounded,
                                  p: p,
                                  textColor: const Color(0xFF0284C7),
                                ),
                              _buildFrostPill(
                                label:
                                    '✨ ${xpSummary.totalXP} XP • Lvl ${xpSummary.levelInfo.level}',
                                p: p,
                                textColor: const Color(0xFFD97706),
                                fillColor: const Color(0xFFFEF3C7)
                                    .withOpacity(isDark ? 0.16 : 0.9),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 310) {
                                return Column(
                                  children: [
                                    _buildStatTile(
                                      label: 'Twin Stage',
                                      value:
                                          'Lvl ${xpSummary.levelInfo.level} • ${xpSummary.levelInfo.title}',
                                      icon: Icons.auto_awesome_rounded,
                                      p: p,
                                    ),
                                    const SizedBox(height: 10),
                                    _buildStatTile(
                                      label: 'Language',
                                      value:
                                          user?.preferredLanguage ?? 'English',
                                      icon: Icons.translate_rounded,
                                      p: p,
                                    ),
                                  ],
                                );
                              }
                              return IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: _buildStatTile(
                                        label: 'Twin Stage',
                                        value:
                                            'Lvl ${xpSummary.levelInfo.level} • ${xpSummary.levelInfo.title}',
                                        icon: Icons.auto_awesome_rounded,
                                        p: p,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _buildStatTile(
                                        label: 'Language',
                                        value:
                                            user?.preferredLanguage ?? 'English',
                                        icon: Icons.translate_rounded,
                                        p: p,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 2. Gender-Appropriate 3D Digital Twin Card
                    IcyNeumorphicCard(
                      key: const Key('profile_digital_twin_card'),
                      borderRadius: 26,
                      padding: EdgeInsets.all(compactWidth ? 14 : 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              IcyNeumorphicIconOrb(
                                icon: Icons.view_in_ar_rounded,
                                size: 42,
                                iconSize: 20,
                                iconColor: p.accentBlue,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Your 3D Digital Twin',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${user?.gender?.twinLabel ?? Twin3DViewerWidget.displayTitleForAppearance(charPref)} • Stage ${visualState.stage}: ${visualState.stageName}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        height: 1.25,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                key: const Key('profile_twin_details_btn'),
                                onPressed: () =>
                                    context.push('/digital-twin-details'),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  backgroundColor:
                                      p.accentBlue.withOpacity(0.10),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: Icon(
                                  Icons.open_in_new_rounded,
                                  size: 14,
                                  color: p.accentBlue,
                                ),
                                label: Text(
                                  'Inspect',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: p.accentBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Twin3DViewerWidget(
                            appearance: charPref,
                            moodLabel:
                                twinModel?.currentEmotionalState ?? 'Calm',
                            stage: visualState.stage,
                            auraColor: p.accentBlue,
                            height: twinViewportHeight,
                            showDetailedControls: false,
                            borderRadius: 20,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 3. Application & Theme Preferences
                    _buildSectionTitle('Application Preferences', p),
                    IcyNeumorphicCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            key: const Key('profile_dark_theme_switch'),
                            title: Text(
                              'Dark Theme',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'Optimized for evening wind-down',
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                            secondary: IcyNeumorphicIconOrb(
                              icon: isDark
                                  ? Icons.dark_mode_rounded
                                  : Icons.dark_mode_outlined,
                              size: 38,
                              iconSize: 19,
                            ),
                            value: isDark,
                            activeColor: p.accentBlue,
                            onChanged: (_) => themeNotifier.toggleTheme(),
                          ),
                          Divider(height: 1, indent: 16, endIndent: 16, color: p.divider),
                          SwitchListTile(
                            key: const Key('profile_demo_mode_switch'),
                            title: Text(
                              'Hackathon Demo Mode',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'Generates simulated sensor readings & mock twin models',
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                            secondary: const IcyNeumorphicIconOrb(
                              icon: Icons.science_outlined,
                              size: 38,
                              iconSize: 19,
                              iconColor: Color(0xFFD97706),
                            ),
                            value: isDemoMode,
                            activeColor: p.accentBlue,
                            onChanged: (_) => ref
                                .read(demoModeProvider.notifier)
                                .toggleDemoMode(),
                          ),
                          Divider(height: 1, indent: 16, endIndent: 16, color: p.divider),
                          SwitchListTile(
                            key: const Key('profile_notifications_switch'),
                            title: Text(
                              'Wellness Notifications',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              _notifications
                                  ? '${_reminders.where((r) => r.enabled).length} of ${_reminders.length} reminders scheduled'
                                  : 'Daily check-in & mindful breathing reminders paused',
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                            secondary: IcyNeumorphicIconOrb(
                              icon: Icons.notifications_outlined,
                              size: 38,
                              iconSize: 19,
                              iconColor: p.accentBlue,
                            ),
                            value: _notifications,
                            activeColor: p.accentBlue,
                            onChanged: (val) async {
                              final res = await NotificationService
                                  .setNotificationsEnabled(val);
                              if (!mounted) return;
                              setState(() {
                                _notifications = val && res.success;
                              });
                              await ref
                                  .read(authStateProvider.notifier)
                                  .syncReminderPreferences();
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(res.message),
                                  backgroundColor: res.permissionDenied
                                      ? AppColors.errorRed
                                      : p.accentBlue,
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, indent: 16, endIndent: 16, color: p.divider),
                          InkWell(
                            onTap: () => setState(
                              () => _showReminderDetails = !_showReminderDetails,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Manage Reminder Schedule',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.accentBlue,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    _showReminderDetails
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 19,
                                    color: p.accentBlue,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_showReminderDetails) ...[
                            Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: p.divider,
                            ),
                            ..._reminders.map(
                              (r) => SwitchListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                title: Text(
                                  r.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  '${r.formattedTime} • ${r.type}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: p.textSecondary,
                                  ),
                                ),
                                value: r.enabled,
                                activeColor: p.accentBlue,
                                onChanged: (enabled) async {
                                  final updated = await NotificationService
                                      .setReminderEnabled(r.id, enabled);
                                  if (mounted) {
                                    setState(() => _reminders = updated);
                                  }
                                  await ref
                                      .read(authStateProvider.notifier)
                                      .syncReminderPreferences();
                                },
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                6,
                                16,
                                12,
                              ),
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final res = await NotificationService
                                        .sendTestNotification();
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(res.message),
                                        backgroundColor: res.success
                                            ? AppColors.accentMintDark
                                            : AppColors.warningOrange,
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.notifications_active_outlined,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Send Test Notification',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 4. Hardware & Cloud Integrations
                    _buildSectionTitle('Hardware & Cloud Integrations', p),
                    IcyNeumorphicCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            leading: const IcyNeumorphicIconOrb(
                              icon: Icons.watch_rounded,
                              size: 38,
                              iconSize: 19,
                            ),
                            title: Text(
                              'ESP32 Wearable Device',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              wearable.isConnected
                                  ? 'Connected: ${wearable.connectedDevice?.name}'
                                  : 'Not connected • Tap to scan',
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                            trailing: Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 15,
                              color: p.textMuted,
                            ),
                            onTap: () => context.push('/wearable-scan'),
                          ),
                          Divider(height: 1, indent: 16, endIndent: 16, color: p.divider),
                          ListTile(
                            leading: const IcyNeumorphicIconOrb(
                              icon: Icons.cloud_outlined,
                              size: 38,
                              iconSize: 19,
                            ),
                            title: Text(
                              'Digital Twin FastAPI Backend',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              _apiBaseUrl != null
                                  ? 'Endpoint: $_apiBaseUrl'
                                  : (ApiClient.hasConfiguredProductionBackend
                                      ? 'Production backend configured'
                                      : 'Not configured (using offline companion fallback)'),
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                            trailing: Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 15,
                              color: p.textMuted,
                            ),
                            onTap: _showApiConfigDialog,
                          ),
                          if (kDebugMode) ...[
                            Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                                color: p.divider),
                            ListTile(
                              leading: const IcyNeumorphicIconOrb(
                                icon: Icons.psychology_outlined,
                                size: 38,
                                iconSize: 19,
                              ),
                              title: Text(
                                'Developer Gemini Key (Debug)',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                'Local debug override when backend is offline',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.textSecondary,
                                ),
                              ),
                              trailing: Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 15,
                                color: p.textMuted,
                              ),
                              onTap: _showGeminiConfigDialog,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 5. Privacy, Security & Account Actions
                    _buildSectionTitle('Privacy & Account Security', p),
                    IcyNeumorphicCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const IcyNeumorphicIconOrb(
                                icon: Icons.lock_outline_rounded,
                                size: 38,
                                iconSize: 19,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Account-Isolated Wellness Vault',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Check-ins, mood history, game progress, and private recordings remain scoped exclusively to your authenticated account.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        height: 1.4,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Divider(height: 1, color: p.divider),
                          const SizedBox(height: 12),
                          InkWell(
                            key: const Key('profile_logout_btn'),
                            onTap: _confirmLogout,
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.errorRed
                                    .withOpacity(isDark ? 0.14 : 0.08),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.errorRed.withOpacity(0.28),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.logout_rounded,
                                    color: AppColors.errorRed,
                                    size: 20,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Sign Out',
                                      style: TextStyle(
                                        color: AppColors.errorRed,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.errorRed,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          ListTile(
                            key: const Key('profile_delete_account_btn'),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                            ),
                            leading: Icon(
                              Icons.delete_forever_rounded,
                              color: p.textMuted,
                            ),
                            title: Text(
                              'Delete Account & Reset Data',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: p.textMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onTap: _confirmDeleteAccount,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
