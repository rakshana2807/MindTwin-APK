import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';
import '../../../gamification/domain/gamification_models.dart';
import '../theme/child_clay_theme.dart';

class ChildDigitalTwinScreen extends ConsumerWidget {
  const ChildDigitalTwinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final twinAsync = ref.watch(digitalTwinProvider);
    final xp = ref.watch(userXpProvider);
    final moods = ref.watch(moodEntriesProvider);

    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ChildClayIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back',
                        onTap: () => context.pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'My 3D Digital Twin',
                          style: ChildClayText.title(20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: twinAsync.when(
                      loading: () =>
                          const ChildLoadingState(message: 'Waking up your Twin...'),
                      error: (_, __) => const ChildEmptyState(
                        icon: Icons.face_retouching_natural_rounded,
                        title: 'Digital Twin Resting',
                        subtitle: 'Log a mood check-in to sync your Twin.',
                      ),
                      data: (twin) {
                        final stage = computeEvolutionStage(
                          twin.totalCheckIns,
                          twin.wellbeingScore,
                        );
                        return ListView(
                          children: [
                            ChildClayCard(
                              glow: true,
                              backgroundColor: ChildClayColors.deepPurple,
                              child: Column(
                                children: [
                                  const ChildAssetAvatar(
                                    assetPath: 'assets/child/explorer_avatar.png',
                                    size: 112,
                                    borderRadius: 56,
                                    borderColor: ChildClayColors.cyanAccent,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    stage.stageName,
                                    style: ChildClayText.title(19),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Level ${xp.levelInfo.level} • ${xp.totalXP} Star Dust',
                                    style: ChildClayText.label(
                                      13,
                                      color: ChildClayColors.cyanAccent,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    stage.stageDescription,
                                    textAlign: TextAlign.center,
                                    style: ChildClayText.body(13.5),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            ChildClayCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Twin Energy & Mood',
                                    style: ChildClayText.title(16),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Wellbeing Score: ${twin.wellbeingScore.round()} / 100',
                                    style: ChildClayText.body(14.5),
                                  ),
                                  Text(
                                    'Check-ins Logged: ${moods.length}',
                                    style: ChildClayText.body(14.5),
                                  ),
                                  Text(
                                    'Sync Status: ${twin.syncStatus}',
                                    style: ChildClayText.label(
                                      12.5,
                                      color: ChildClayColors.cyanAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            ChildClayButton(
                              label: 'Check In to Boost Twin',
                              icon: Icons.auto_awesome_rounded,
                              onPressed: () => context.push('/mood-checkin'),
                            ),
                          ],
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

class ChildEditProfileScreen extends ConsumerStatefulWidget {
  const ChildEditProfileScreen({super.key});

  @override
  ConsumerState<ChildEditProfileScreen> createState() =>
      _ChildEditProfileScreenState();
}

class _ChildEditProfileScreenState
    extends ConsumerState<ChildEditProfileScreen> {
  late final TextEditingController _nameCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _nameCtrl = TextEditingController(text: user?.fullName ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final user = ref.read(currentUserProvider);
    if (user == null || _nameCtrl.text.trim().isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(authStateProvider.notifier)
          .updateUser(user.copyWith(fullName: _nameCtrl.text.trim()));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated! ✨')),
        );
        context.pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ChildClayIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back',
                        onTap: () => context.pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Edit Explorer Profile',
                          style: ChildClayText.title(20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ChildClayCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _nameCtrl,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(
                            labelText: 'Explorer Name',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Age: ${user?.age ?? '--'} yrs • Child Explorer',
                          style: ChildClayText.label(
                            13,
                            color: ChildClayColors.cyanAccent,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ChildClayButton(
                          label: _saving ? 'Saving...' : 'Save Changes',
                          icon: Icons.check_rounded,
                          onPressed: _saving ? null : _save,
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

class ChildVideoHistoryScreen extends ConsumerWidget {
  const ChildVideoHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final videos = ref.watch(videoCheckinsProvider);
    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ChildClayIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back',
                        onTap: () => context.pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Video Check-ins',
                          style: ChildClayText.title(20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: videos.isEmpty
                        ? ChildEmptyState(
                            icon: Icons.videocam_rounded,
                            title: 'No Video Check-ins Yet',
                            subtitle:
                                'Record a short private hello when you want to share how your day went.',
                            actionLabel: 'Record Video',
                            onAction: () => context.push('/video-checkin'),
                          )
                        : ListView.separated(
                            itemCount: videos.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final v = videos[i];
                              return ChildClayCard(
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.videocam_rounded,
                                    color: ChildClayColors.neonPink,
                                  ),
                                  title: Text(
                                    v.mood ?? 'Video Check-in',
                                    style: ChildClayText.title(15.5),
                                  ),
                                  subtitle: Text(
                                    '${v.durationSeconds}s',
                                    style: ChildClayText.body(13),
                                  ),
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
