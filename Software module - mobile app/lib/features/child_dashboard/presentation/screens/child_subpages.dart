import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../../../providers/app_providers.dart';
import '../../../activities/domain/activity_models.dart';
import '../../domain/child_l10n.dart';
import '../theme/child_clay_theme.dart';

class _ChildPageScaffold extends StatelessWidget {
  final String title;
  final Widget child;

  const _ChildPageScaffold({
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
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
                        child: Text(title, style: ChildClayText.title(20)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChildAchievementsScreen extends ConsumerWidget {
  const ChildAchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final xp = ref.watch(userXpProvider);
    final moods = ref.watch(moodEntriesProvider);
    final activities = ref.watch(activityHistoryProvider).value ?? const [];
    final garden = ref.watch(gardenStateProvider).value;

    final badges = [
      (
        title: 'First Star Check-in',
        desc: 'Log your first mood check-in',
        unlocked: moods.isNotEmpty,
        icon: Icons.star_rounded,
        color: ChildClayColors.cyanAccent,
      ),
      (
        title: 'Garden Friend',
        desc: 'Grow plants in your Magic Garden',
        unlocked: (garden?.plants.isNotEmpty ?? false),
        icon: Icons.local_florist_rounded,
        color: ChildClayColors.neonPink,
      ),
      (
        title: 'Calm Explorer',
        desc: 'Complete 3 wellness activities',
        unlocked: activities.length >= 3,
        icon: Icons.self_improvement_rounded,
        color: ChildClayColors.neonPurple,
      ),
      (
        title: 'Star Collector',
        desc: 'Earn 100 Star Dust XP',
        unlocked: xp.totalXP >= 100,
        icon: Icons.auto_awesome_rounded,
        color: ChildClayColors.cyanAccent,
      ),
    ];

    return _ChildPageScaffold(
      title: 'My Badges',
      child: ListView(
        children: [
          ChildClayCard(
            backgroundColor: ChildClayColors.deepPurple,
            child: Row(
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  size: 38,
                  color: ChildClayColors.cyanAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Level ${xp.levelInfo.level} Explorer',
                        style: ChildClayText.title(17),
                      ),
                      Text(
                        '${xp.totalXP} Star Dust earned',
                        style: ChildClayText.body(13.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final b in badges) ...[
            ChildClayCard(
              borderColor: b.unlocked
                  ? b.color.withOpacity(0.6)
                  : ChildClayColors.outlineGlow.withOpacity(0.2),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: b.unlocked
                        ? b.color.withOpacity(0.22)
                        : ChildClayColors.secondaryBg,
                    child: Icon(
                      b.icon,
                      color: b.unlocked ? b.color : Colors.white38,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.title, style: ChildClayText.title(15.5)),
                        Text(b.desc, style: ChildClayText.label(12)),
                      ],
                    ),
                  ),
                  Icon(
                    b.unlocked ? Icons.check_circle_rounded : Icons.lock_rounded,
                    color: b.unlocked ? ChildClayColors.cyanAccent : Colors.white38,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class ChildNotificationsScreen extends ConsumerWidget {
  const ChildNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final lang = ref.watch(mindyChatProvider).selectedLanguage;
    final l10n = ChildL10n(lang);

    final quotes = [
      (
        title: l10n.tr(
          'Daily Sparkle Quote ✨',
          ta: 'இன்றைய பொன்மொழி ✨',
          tanglish: 'Today Sparkle Quote ✨',
        ),
        body: l10n.tr(
          'Every big feeling is like a cloud — it floats by, and your sky stays bright.',
          ta: 'ஒவ்வொரு பெரிய உணர்வும் ஒரு மேகம் போல — அது கடந்து செல்லும், உங்கள் வானம் பிரகாசமாக இருக்கும்.',
          tanglish: 'Ovvoru big feeling-um cloud maari dhaan — adhu poidum, unga sky bright ah irukkum.',
        ),
      ),
      (
        title: l10n.tr(
          'Magic Garden Reminder 🌱',
          ta: 'தோட்ட நினைவூட்டல் 🌱',
          tanglish: 'Garden Reminder 🌱',
        ),
        body: l10n.tr(
          'One quick mood check-in waters your glowing flowers today!',
          ta: 'ஒரு சிறிய மனநிலை பதிவு இன்று உங்கள் பூக்களுக்கு நீர் ஊற்றும்!',
          tanglish: 'Oru chinna mood check-in unga flowers-ku water pannum!',
        ),
      ),
    ];

    return _ChildPageScaffold(
      title: l10n.notifications,
      child: ListView(
        children: [
          ChildClayCard(
            child: Row(
              children: [
                const Icon(
                  Icons.notifications_active_rounded,
                  color: ChildClayColors.neonPink,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Gentle Daily Reminders',
                    style: ChildClayText.title(15.5),
                  ),
                ),
                Switch(
                  value: user?.notificationsEnabled ?? true,
                  activeColor: ChildClayColors.cyanAccent,
                  activeTrackColor: ChildClayColors.primaryCta,
                  onChanged: (val) async {
                    if (user == null) return;
                    await ref
                        .read(authStateProvider.notifier)
                        .updateUser(user.copyWith(notificationsEnabled: val));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final q in quotes) ...[
            ChildClayCard(
              backgroundColor: ChildClayColors.deepPurple,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(q.title, style: ChildClayText.title(16)),
                  const SizedBox(height: 6),
                  Text(q.body, style: ChildClayText.body(14)),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class ChildLanguageScreen extends ConsumerWidget {
  const ChildLanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(mindyChatProvider).selectedLanguage;
    final options = [
      (
        id: 'English',
        title: 'English',
        subtitle: 'Friendly English across Mindy & activities',
      ),
      (
        id: 'Tamil',
        title: 'தமிழ் (Tamil)',
        subtitle: 'தமிழில் Mindy உடன் பேசுங்கள்',
      ),
      (
        id: 'Tanglish',
        title: 'Tanglish',
        subtitle: 'Natural Tamil + English mix',
      ),
    ];

    return _ChildPageScaffold(
      title: 'Choose Language',
      child: ListView(
        children: [
          for (final opt in options) ...[
            ChildClayCard(
              borderColor: currentLang == opt.id
                  ? ChildClayColors.cyanAccent
                  : ChildClayColors.outlineGlow.withOpacity(0.35),
              backgroundColor: currentLang == opt.id
                  ? ChildClayColors.primaryCta
                  : ChildClayColors.cardBg,
              onTap: () async {
                ref.read(mindyChatProvider.notifier).setLanguage(opt.id);
                final user = ref.read(currentUserProvider);
                if (user != null) {
                  await ref
                      .read(authStateProvider.notifier)
                      .updateUser(user.copyWith(preferredLanguage: opt.id));
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Language updated to ${opt.id}')),
                  );
                }
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(opt.title, style: ChildClayText.title(16.5)),
                        const SizedBox(height: 2),
                        Text(opt.subtitle, style: ChildClayText.body(13)),
                      ],
                    ),
                  ),
                  if (currentLang == opt.id)
                    const Icon(
                      Icons.check_circle_rounded,
                      color: ChildClayColors.cyanAccent,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class ChildSensorsScreen extends ConsumerWidget {
  const ChildSensorsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wearable = ref.watch(wearableProvider);
    final latest = wearable.latestReading;
    final isConnected = wearable.isConnected;

    return _ChildPageScaffold(
      title: 'Explorer Sensors',
      child: ListView(
        children: [
          ChildClayCard(
            backgroundColor: ChildClayColors.deepPurple,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      isConnected
                          ? Icons.bluetooth_connected_rounded
                          : Icons.bluetooth_searching_rounded,
                      color: isConnected
                          ? ChildClayColors.cyanAccent
                          : ChildClayColors.neonPink,
                      size: 30,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isConnected
                                ? 'Explorer Band Connected'
                                : 'No Band Connected Yet',
                            style: ChildClayText.title(16.5),
                          ),
                          Text(
                            isConnected
                                ? 'Live telemetry is streaming safely'
                                : 'MindTwin works great without a band too!',
                            style: ChildClayText.body(13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ChildClayButton(
                  label: isConnected ? 'Manage Sensor Band' : 'Scan for Band',
                  icon: Icons.watch_rounded,
                  onPressed: () => context.push('/wearable-scan'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (latest != null)
            ChildClayCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Latest Readings', style: ChildClayText.title(16)),
                  const SizedBox(height: 10),
                  Text(
                    'Heart Rate: ${latest.heartRate?.toStringAsFixed(0) ?? '--'} bpm',
                    style: ChildClayText.body(14.5),
                  ),
                  Text(
                    'SpO2: ${latest.spo2?.toStringAsFixed(0) ?? '--'}%',
                    style: ChildClayText.body(14.5),
                  ),
                  Text(
                    'Temperature: ${latest.skinTemperature?.toStringAsFixed(1) ?? '--'} °C',
                    style: ChildClayText.body(14.5),
                  ),
                ],
              ),
            )
          else
            ChildClayCard(
              child: Text(
                'Connect an optional ESP32 Explorer Band to see real heart rate and movement readings. We never show fake sensor numbers.',
                style: ChildClayText.body(13.5),
              ),
            ),
        ],
      ),
    );
  }
}

class ChildMoodHistoryScreen extends ConsumerWidget {
  const ChildMoodHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moods = ref.watch(moodEntriesProvider);

    return _ChildPageScaffold(
      title: 'Mood Calendar & Reports',
      child: ListView(
        children: [
          Row(
            children: [
              Expanded(
                child: ChildClayButton(
                  label: 'Full Insights',
                  icon: Icons.insights_rounded,
                  onPressed: () => context.push('/insights'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChildClayButton(
                  label: 'Check In',
                  icon: Icons.mood_rounded,
                  primary: false,
                  onPressed: () => context.push('/mood-checkin'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (moods.isEmpty)
            ChildClayCard(
              child: Text(
                'No mood check-ins yet. Tap "Let\'s Check In" on the Home screen to start!',
                style: ChildClayText.body(14),
              ),
            )
          else
            for (final m in moods.take(10)) ...[
              ChildClayCard(
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: ChildClayColors.deepPurple,
                      child: Text(
                        m.mood.isNotEmpty ? m.mood[0].toUpperCase() : 'M',
                        style: ChildClayText.title(
                          16,
                          color: ChildClayColors.cyanAccent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.mood, style: ChildClayText.title(15.5)),
                          if (m.notes != null && m.notes!.trim().isNotEmpty)
                            Text(
                              m.notes!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ChildClayText.body(12.5),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      '${m.stressLevel}/10',
                      style: ChildClayText.label(
                        13,
                        color: ChildClayColors.neonPink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class ChildMeditationScreen extends ConsumerStatefulWidget {
  const ChildMeditationScreen({super.key});

  @override
  ConsumerState<ChildMeditationScreen> createState() =>
      _ChildMeditationScreenState();
}

class _ChildMeditationScreenState extends ConsumerState<ChildMeditationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathCtrl;
  bool _running = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void dispose() {
    _breathCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleSession() async {
    if (_running) {
      _breathCtrl.stop();
      setState(() => _running = false);
      return;
    }
    setState(() {
      _running = true;
      _completed = false;
    });
    _breathCtrl.repeat(reverse: true);
    final lang = ref.read(mindyChatProvider).selectedLanguage;
    ref.read(voiceServiceProvider).speakText(
          'Breathe in slowly like a floating cloud, and breathe out gently.',
          lang,
        );
  }

  Future<void> _finishAndSave() async {
    _breathCtrl.stop();
    setState(() {
      _running = false;
      _completed = true;
    });
    await ref.read(activityHistoryProvider.notifier).logCompletion(
          ActivityCompletionRecord(
            id: const Uuid().v4(),
            activityId: 'focus-meditation',
            activityTitle: 'Cozy Cloud Breathing',
            completedAt: DateTime.now(),
            durationSeconds: 60,
            feedbackNote: 'Child Calm & Breathe session',
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return _ChildPageScaffold(
      title: 'Calm & Breathe',
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: AnimatedBuilder(
                animation: _breathCtrl,
                builder: (_, __) {
                  final scale = 0.85 + _breathCtrl.value * 0.35;
                  final inhale = _breathCtrl.status == AnimationStatus.forward;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: _running ? scale : 1.0,
                        child: const ChildAssetAvatar(
                          assetPath: 'assets/child/meditation_cloud.png',
                          size: 160,
                          borderRadius: 80,
                          borderColor: ChildClayColors.cyanAccent,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        _completed
                            ? 'Awesome Calm Star! ✨'
                            : (_running
                                ? (inhale ? 'Breathe In... 🌬️' : 'Breathe Out... ☁️')
                                : 'Ready for Cozy Cloud Breathing?'),
                        textAlign: TextAlign.center,
                        style: ChildClayText.title(19),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: ChildClayButton(
                  label: _running ? 'Pause' : 'Start with Voice',
                  icon: _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  onPressed: _toggleSession,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChildClayButton(
                  label: 'Done (+XP)',
                  icon: Icons.check_rounded,
                  primary: false,
                  onPressed: _finishAndSave,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
