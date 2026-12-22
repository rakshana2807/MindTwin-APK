import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../providers/app_providers.dart';
import '../../../gamification/domain/gamification_models.dart';
import '../../domain/senior_family_provider.dart';
import '../theme/senior_colors.dart';
import '../theme/senior_text_styles.dart';
import '../widgets/senior_widgets.dart';

class SeniorDigitalTwinScreen extends ConsumerWidget {
  const SeniorDigitalTwinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final twinAsync = ref.watch(digitalTwinProvider);
    final moods = ref.watch(moodEntriesProvider);
    final xp = ref.watch(userXpProvider);

    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SeniorAppBar(title: 'My Digital Twin'),
                  const SizedBox(height: 16),
                  Expanded(
                    child: twinAsync.when(
                      loading: () => const SeniorLoadingState(),
                      error: (_, __) => const SeniorEmptyState(
                        icon: Icons.person_outline_rounded,
                        title: 'Digital Twin Unavailable',
                        subtitle: 'Log a mood check-in to calibrate.',
                      ),
                      data: (twin) {
                        final stage = computeEvolutionStage(
                          twin.totalCheckIns,
                          twin.wellbeingScore,
                        );
                        return ListView(
                          children: [
                            SeniorClayCard(
                              backgroundColor: SeniorColors.lightOrangeSurface,
                              borderColor: SeniorColors.secondaryBorder,
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.wb_sunny_rounded,
                                    size: 54,
                                    color: SeniorColors.primaryOrange,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(stage.stageName,
                                      style: SeniorTextStyles.heading(20)),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Level ${xp.levelInfo.level} • Wellbeing ${twin.wellbeingScore.round()}/100',
                                    style: SeniorTextStyles.label(14),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    stage.stageDescription,
                                    textAlign: TextAlign.center,
                                    style: SeniorTextStyles.body(14.5),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            SeniorClayCard(
                              child: Text(
                                'Check-ins Recorded: ${moods.length}\nSync Status: ${twin.syncStatus}',
                                style: SeniorTextStyles.body(15.5),
                              ),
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

class SeniorSensorsScreen extends ConsumerWidget {
  const SeniorSensorsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wearable = ref.watch(wearableProvider);
    final latest = wearable.latestReading;

    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 98),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SeniorAppBar(title: 'Wellness Sensors'),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView(
                      children: [
                        SeniorClayCard(
                          backgroundColor: SeniorColors.lightOrangeSurface,
                          borderColor: SeniorColors.secondaryBorder,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    wearable.isConnected
                                        ? Icons.bluetooth_connected_rounded
                                        : Icons.watch_outlined,
                                    size: 32,
                                    color: SeniorColors.primaryOrange,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          wearable.isConnected
                                              ? 'Sensor Band Connected'
                                              : 'No Sensor Connected',
                                          style: SeniorTextStyles.title(17.5),
                                        ),
                                        Text(
                                          wearable.isConnected
                                              ? 'Live readings active'
                                              : 'Optional — MindTwin works fully without a wearable.',
                                          style: SeniorTextStyles.body(13.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              SeniorPrimaryButton(
                                label: wearable.isScanning
                                    ? 'Scanning...'
                                    : (wearable.isConnected
                                        ? 'Disconnect'
                                        : 'Scan for Wearable'),
                                icon: Icons.bluetooth_searching_rounded,
                                onPressed: wearable.isScanning
                                    ? null
                                    : () {
                                        if (wearable.isConnected) {
                                          ref
                                              .read(wearableProvider.notifier)
                                              .disconnect();
                                        } else {
                                          ref
                                              .read(wearableProvider.notifier)
                                              .startScan();
                                        }
                                      },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (latest != null)
                          SeniorClayCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Available Readings',
                                    style: SeniorTextStyles.title(17)),
                                const SizedBox(height: 8),
                                Text(
                                  'Heart Rate: ${latest.heartRate?.toStringAsFixed(0) ?? '--'} bpm\n'
                                  'SpO2: ${latest.spo2?.toStringAsFixed(0) ?? '--'}%\n'
                                  'Temperature: ${latest.skinTemperature?.toStringAsFixed(1) ?? '--'} °C',
                                  style: SeniorTextStyles.body(15.5),
                                ),
                              ],
                            ),
                          )
                        else
                          const SeniorClayCard(
                            child: Text(
                              'No live readings yet. We never display fabricated sensor values.',
                              style: TextStyle(
                                fontSize: 15,
                                color: SeniorColors.secondaryText,
                              ),
                            ),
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

class SeniorFamilySupportScreen extends ConsumerWidget {
  const SeniorFamilySupportScreen({super.key});

  Future<void> _confirmCall(
    BuildContext context,
    SeniorFamilyContact contact,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Call ${contact.name}?', style: SeniorTextStyles.title(19)),
        content: Text(
          '${contact.relationship} • ${contact.phoneNumber}',
          style: SeniorTextStyles.body(15.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.call_rounded, size: 18),
            label: const Text('Call'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (!kIsWeb) {
      await Permission.phone.request();
    }
    await Clipboard.setData(ClipboardData(text: contact.phoneNumber));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Ready to call ${contact.name} (${contact.phoneNumber}) — copied!',
          ),
        ),
      );
    }
  }

  Future<void> _openForm(
    BuildContext context,
    WidgetRef ref, {
    SeniorFamilyContact? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phoneNumber ?? '');
    String relation = existing?.relationship ?? 'Daughter';
    const relations = ['Daughter', 'Son', 'Spouse', 'Sibling', 'Family'];
    if (!relations.contains(relation)) relation = 'Family';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'Add Family Contact' : 'Edit Family Contact',
                style: SeniorTextStyles.heading(20),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: relations.map((r) {
                  final sel = relation == r;
                  return ChoiceChip(
                    label: Text(r),
                    selected: sel,
                    selectedColor: SeniorColors.primaryOrange,
                    backgroundColor: SeniorColors.lightOrangeSurface,
                    labelStyle: SeniorTextStyles.label(
                      13.5,
                      color: sel ? Colors.white : SeniorColors.primaryText,
                    ),
                    onSelected: (_) => setModalState(() => relation = r),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number'),
              ),
              const SizedBox(height: 16),
              SeniorPrimaryButton(
                label: existing == null ? 'Save Contact' : 'Update Contact',
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty ||
                      phoneCtrl.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
              ),
            ],
          ),
        ),
      ),
    );

    if (saved == true) {
      if (existing == null) {
        await ref.read(seniorFamilyContactsProvider.notifier).addContact(
              name: nameCtrl.text,
              relationship: relation,
              phoneNumber: phoneCtrl.text,
            );
      } else {
        await ref.read(seniorFamilyContactsProvider.notifier).updateContact(
              existing.copyWith(
                name: nameCtrl.text.trim(),
                relationship: relation,
                phoneNumber: phoneCtrl.text.trim(),
              ),
            );
      }
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(seniorFamilyContactsProvider);

    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SeniorAppBar(
                    title: 'My Support — Family',
                    trailing: SeniorIconButton(
                      icon: Icons.person_add_rounded,
                      tooltip: 'Add Family Contact',
                      backgroundColor: SeniorColors.primaryOrange,
                      iconColor: Colors.white,
                      onTap: () => _openForm(context, ref),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: contacts.isEmpty
                        ? SeniorEmptyState(
                            icon: Icons.family_restroom_rounded,
                            title: 'No Family Contacts Yet',
                            subtitle:
                                'Add a loved one so you can call them with one tap.',
                            actionLabel: 'Add Family Contact',
                            onAction: () => _openForm(context, ref),
                          )
                        : ListView.separated(
                            itemCount: contacts.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (_, i) {
                              final c = contacts[i];
                              return SeniorClayCard(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 24,
                                          backgroundColor:
                                              SeniorColors.lightOrangeSurface,
                                          child: Text(
                                            c.name.isNotEmpty
                                                ? c.name[0].toUpperCase()
                                                : 'F',
                                            style: SeniorTextStyles.title(
                                              18,
                                              color: SeniorColors.deepOrange,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(c.name,
                                                  style: SeniorTextStyles.title(
                                                      17)),
                                              Text(
                                                '${c.relationship} • ${c.phoneNumber}',
                                                style:
                                                    SeniorTextStyles.body(14),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.edit_rounded,
                                              color: SeniorColors.primaryOrange),
                                          onPressed: () => _openForm(
                                            context,
                                            ref,
                                            existing: c,
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              color: SeniorColors.deepOrange),
                                          onPressed: () => ref
                                              .read(seniorFamilyContactsProvider
                                                  .notifier)
                                              .deleteContact(c.id),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    SeniorPrimaryButton(
                                      label: 'Call ${c.name}',
                                      icon: Icons.call_rounded,
                                      onPressed: () => _confirmCall(context, c),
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

class SeniorNotificationsScreen extends ConsumerWidget {
  const SeniorNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    const quotes = [
      'Each sunrise brings a fresh, gentle beginning.',
      'A calm breath is always just one moment away.',
      'Your steady daily steps matter more than speed.',
    ];

    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SeniorAppBar(title: 'Quotes & Reminders'),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView(
                      children: [
                        SeniorClayCard(
                          child: Row(
                            children: [
                              const Icon(
                                Icons.notifications_active_rounded,
                                color: SeniorColors.primaryOrange,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Daily Morning Reminders',
                                  style: SeniorTextStyles.title(16),
                                ),
                              ),
                              Switch(
                                value: user?.notificationsEnabled ?? true,
                                activeColor: SeniorColors.primaryOrange,
                                onChanged: (val) async {
                                  if (user == null) return;
                                  await ref
                                      .read(authStateProvider.notifier)
                                      .updateUser(user.copyWith(
                                          notificationsEnabled: val));
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        const SeniorSectionHeader(title: 'Morning Quotes'),
                        const SizedBox(height: 8),
                        for (final q in quotes) ...[
                          SeniorClayCard(
                            backgroundColor: SeniorColors.lightOrangeSurface,
                            borderColor: SeniorColors.secondaryBorder,
                            child: Text('“$q”',
                                style: SeniorTextStyles.title(15.5)),
                          ),
                          const SizedBox(height: 10),
                        ],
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

class SeniorProfileScreen extends ConsumerWidget {
  const SeniorProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final lang = ref.watch(mindyChatProvider).selectedLanguage;
    final name = (user?.fullName.trim().isNotEmpty ?? false)
        ? user!.fullName.trim()
        : 'Friend';

    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Profile & Settings',
                          style: SeniorTextStyles.heading(22)),
                      SeniorIconButton(
                        icon: Icons.edit_rounded,
                        tooltip: 'Edit Profile',
                        onTap: () => context.push('/edit-profile'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SeniorClayCard(
                    backgroundColor: SeniorColors.lightOrangeSurface,
                    borderColor: SeniorColors.secondaryBorder,
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 32,
                          backgroundColor: SeniorColors.primaryOrange,
                          child: Icon(Icons.person_rounded,
                              color: Colors.white, size: 34),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: SeniorTextStyles.heading(20)),
                              Text(
                                'Age ${user?.age ?? '--'} • Warm Sunrise Wellness',
                                style: SeniorTextStyles.body(14),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ProfileNavTile(
                    icon: Icons.family_restroom_rounded,
                    label: 'My Support — Family Contacts',
                    onTap: () => context.push('/senior/family'),
                  ),
                  const SizedBox(height: 10),
                  _ProfileNavTile(
                    icon: Icons.translate_rounded,
                    label: 'Language ($lang)',
                    onTap: () => context.push('/senior/language'),
                  ),
                  const SizedBox(height: 10),
                  _ProfileNavTile(
                    icon: Icons.history_rounded,
                    label: 'Mood History',
                    onTap: () => context.push('/mood-history'),
                  ),
                  const SizedBox(height: 10),
                  _ProfileNavTile(
                    icon: Icons.description_rounded,
                    label: 'Wellness Reports & PDF',
                    onTap: () => context.push('/senior/reports'),
                  ),
                  const SizedBox(height: 10),
                  _ProfileNavTile(
                    icon: Icons.face_retouching_natural_rounded,
                    label: 'Digital Twin Overview',
                    onTap: () => context.push('/digital-twin-details'),
                  ),
                  const SizedBox(height: 20),
                  SeniorPrimaryButton(
                    label: 'Sign Out',
                    icon: Icons.logout_rounded,
                    outlined: true,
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

class _ProfileNavTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ProfileNavTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SeniorClayCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: SeniorColors.primaryOrange, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: SeniorTextStyles.title(15.5))),
          const Icon(Icons.chevron_right_rounded,
              color: SeniorColors.deepOrange),
        ],
      ),
    );
  }
}

class SeniorEditProfileScreen extends ConsumerStatefulWidget {
  const SeniorEditProfileScreen({super.key});

  @override
  ConsumerState<SeniorEditProfileScreen> createState() =>
      _SeniorEditProfileScreenState();
}

class _SeniorEditProfileScreenState
    extends ConsumerState<SeniorEditProfileScreen> {
  late final TextEditingController _nameCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl =
        TextEditingController(text: ref.read(currentUserProvider)?.fullName ?? '');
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
          const SnackBar(content: Text('Profile updated.')),
        );
        context.pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SeniorAppBar(title: 'Edit Profile'),
                  const SizedBox(height: 18),
                  SeniorClayCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _nameCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Full Name'),
                        ),
                        const SizedBox(height: 16),
                        SeniorPrimaryButton(
                          label: _saving ? 'Saving...' : 'Save Changes',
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

class SeniorLanguageScreen extends ConsumerWidget {
  const SeniorLanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(mindyChatProvider).selectedLanguage;
    const langs = [
      (id: 'English', title: 'English'),
      (id: 'Tamil', title: 'தமிழ் (Tamil)'),
      (id: 'Tanglish', title: 'Tanglish'),
    ];
    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SeniorAppBar(title: 'Language'),
                  const SizedBox(height: 16),
                  for (final l in langs) ...[
                    SeniorClayCard(
                      backgroundColor: current == l.id
                          ? SeniorColors.lightOrangeSurface
                          : SeniorColors.whiteCard,
                      borderColor: current == l.id
                          ? SeniorColors.primaryOrange
                          : SeniorColors.border,
                      onTap: () async {
                        ref.read(mindyChatProvider.notifier).setLanguage(l.id);
                        final u = ref.read(currentUserProvider);
                        if (u != null) {
                          await ref
                              .read(authStateProvider.notifier)
                              .updateUser(u.copyWith(preferredLanguage: l.id));
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Language changed to ${l.id}'),
                            ),
                          );
                        }
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(l.title,
                                style: SeniorTextStyles.title(17)),
                          ),
                          if (current == l.id)
                            const Icon(Icons.check_circle_rounded,
                                color: SeniorColors.primaryOrange),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SeniorVideoHistoryScreen extends ConsumerWidget {
  const SeniorVideoHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final videos = ref.watch(videoCheckinsProvider);
    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SeniorAppBar(title: 'Video Check-in History'),
                  const SizedBox(height: 16),
                  Expanded(
                    child: videos.isEmpty
                        ? SeniorEmptyState(
                            icon: Icons.videocam_rounded,
                            title: 'No Video Check-ins Yet',
                            subtitle:
                                'Record a quick morning hello whenever you like.',
                            actionLabel: 'Record Video',
                            onAction: () => context.push('/video-checkin'),
                          )
                        : ListView.separated(
                            itemCount: videos.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final v = videos[i];
                              return SeniorClayCard(
                                child: ListTile(
                                  leading: const Icon(Icons.videocam_rounded,
                                      color: SeniorColors.primaryOrange),
                                  title: Text(v.mood ?? 'Video Check-in',
                                      style: SeniorTextStyles.title(16)),
                                  subtitle: Text('${v.durationSeconds}s',
                                      style: SeniorTextStyles.body(14)),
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
