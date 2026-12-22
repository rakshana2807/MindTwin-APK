import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../../../providers/app_providers.dart';
import '../../../activities/domain/activity_models.dart';
import '../../../activities/presentation/widgets/activity_modal_sheet.dart';
import '../theme/senior_colors.dart';
import '../theme/senior_text_styles.dart';
import '../theme/senior_theme.dart';
import '../widgets/senior_widgets.dart';

class SeniorActivitiesScreen extends ConsumerStatefulWidget {
  const SeniorActivitiesScreen({super.key});

  @override
  ConsumerState<SeniorActivitiesScreen> createState() =>
      _SeniorActivitiesScreenState();
}

class _SeniorActivitiesScreenState
    extends ConsumerState<SeniorActivitiesScreen> {
  String _filter = 'wellness'; // 'wellness', 'games', 'all'

  void _openActivity(ActivityItem activity) {
    final history = ref.read(activityHistoryProvider).value ?? const [];
    final stats = ActivityGameStats.fromRecords(activity.id, history);
    final capReached = HealthyRewardPolicy.isDailyCapReached(history);
    final progress = ref.read(gameProgressProvider)[activity.id];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: SeniorColors.mainBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (modalCtx) => Theme(
        data: SeniorTheme.themeData,
        child: ActivityModalSheet(
          activity: activity,
          initialStats: stats,
          initialGameProgress: progress,
          onLevelUnlocked: (lvl) => ref
              .read(gameProgressProvider.notifier)
              .unlockLevel(activity.id, lvl),
          isDailyXpCapReached: capReached,
          onClose: () => Navigator.pop(modalCtx),
          onComplete: (record) async {
            await ref
                .read(activityHistoryProvider.notifier)
                .logCompletion(record);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(activityHistoryProvider).value ?? const [];
    final items = activityCatalog.where((a) {
      if (_filter == 'wellness') return a.category != 'games';
      if (_filter == 'games') return a.category == 'games';
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 98),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SeniorClayCard(
                    backgroundColor: SeniorColors.lightOrangeSurface,
                    borderColor: SeniorColors.secondaryBorder,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.spa_rounded,
                          size: 32,
                          color: SeniorColors.primaryOrange,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Wellness Activities',
                                  style: SeniorTextStyles.title(19)),
                              Text(
                                '${history.length} sessions completed',
                                style: SeniorTextStyles.body(13.5),
                              ),
                            ],
                          ),
                        ),
                        SeniorIconButton(
                          icon: Icons.self_improvement_rounded,
                          tooltip: 'Guided Meditation',
                          onTap: () => context.push('/senior/meditation'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final tab in const [
                        (id: 'wellness', label: 'Wellness'),
                        (id: 'games', label: 'Brain Games'),
                        (id: 'all', label: 'All (14)'),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: GestureDetector(
                              onTap: () => setState(() => _filter = tab.id),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                decoration: BoxDecoration(
                                  color: _filter == tab.id
                                      ? SeniorColors.primaryOrange
                                      : SeniorColors.whiteCard,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _filter == tab.id
                                        ? SeniorColors.primaryOrange
                                        : SeniorColors.border,
                                  ),
                                ),
                                child: Text(
                                  tab.label,
                                  textAlign: TextAlign.center,
                                  style: SeniorTextStyles.label(
                                    13.5,
                                    color: _filter == tab.id
                                        ? Colors.white
                                        : SeniorColors.deepOrange,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final act = items[index];
                        final stats =
                            ActivityGameStats.fromRecords(act.id, history);
                        return SeniorClayCard(
                          onTap: () => _openActivity(act),
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor:
                                    SeniorColors.lightOrangeSurface,
                                child: Icon(
                                  act.category == 'games'
                                      ? Icons.extension_rounded
                                      : Icons.spa_rounded,
                                  color: SeniorColors.primaryOrange,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(act.title,
                                        style: SeniorTextStyles.title(16.5)),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${act.durationMinutes} min${stats.sessionsPlayed > 0 ? ' • ${stats.sessionsPlayed}x done' : ''}',
                                      style: SeniorTextStyles.body(13.5),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 16,
                                color: SeniorColors.primaryOrange,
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

class SeniorMeditationScreen extends ConsumerStatefulWidget {
  const SeniorMeditationScreen({super.key});

  @override
  ConsumerState<SeniorMeditationScreen> createState() =>
      _SeniorMeditationScreenState();
}

class _SeniorMeditationScreenState
    extends ConsumerState<SeniorMeditationScreen> {
  static const int _totalSeconds = 120;
  int _remaining = _totalSeconds;
  bool _running = false;
  bool _completed = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startOrResume() {
    setState(() {
      _running = true;
      _completed = false;
    });
    final lang = ref.read(mindyChatProvider).selectedLanguage;
    ref.read(voiceServiceProvider).speakText(
          'Sit comfortably. Breathe in slowly, and let your shoulders relax as you breathe out.',
          lang,
        );
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining <= 1) {
        _completeSession();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() => _running = false);
  }

  Future<void> _completeSession() async {
    _timer?.cancel();
    setState(() {
      _running = false;
      _completed = true;
      _remaining = 0;
    });
    await ref.read(activityHistoryProvider.notifier).logCompletion(
          ActivityCompletionRecord(
            id: const Uuid().v4(),
            activityId: 'focus-meditation',
            activityTitle: 'Warm Sunrise Breathing',
            completedAt: DateTime.now(),
            durationSeconds: _totalSeconds - _remaining,
            feedbackNote: 'Senior Guided Meditation',
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final mins = (_remaining ~/ 60).toString().padLeft(2, '0');
    final secs = (_remaining % 60).toString().padLeft(2, '0');
    final progress = 1.0 - (_remaining / _totalSeconds);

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
                  const SeniorAppBar(title: 'Guided Meditation'),
                  const SizedBox(height: 18),
                  Expanded(
                    child: SeniorClayCard(
                      backgroundColor: SeniorColors.lightOrangeSurface,
                      borderColor: SeniorColors.secondaryBorder,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.self_improvement_rounded,
                            size: 64,
                            color: SeniorColors.primaryOrange,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _completed
                                ? 'Session Complete'
                                : '$mins:$secs',
                            style: SeniorTextStyles.heading(36),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _completed
                                ? 'Wonderful calm moment saved to your wellness history.'
                                : (_running
                                    ? 'Breathe in gently... breathe out slowly.'
                                    : 'Tap Start to begin a 2-minute calm breathing session with voice guidance.'),
                            textAlign: TextAlign.center,
                            style: SeniorTextStyles.body(15.5),
                          ),
                          const SizedBox(height: 20),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: progress.clamp(0.0, 1.0),
                              minHeight: 12,
                              backgroundColor: Colors.white,
                              valueColor: const AlwaysStoppedAnimation(
                                SeniorColors.primaryOrange,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: SeniorPrimaryButton(
                          label: _running ? 'Pause' : 'Start / Resume',
                          icon: _running
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          onPressed: _running ? _pause : _startOrResume,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SeniorPrimaryButton(
                          label: 'Complete',
                          icon: Icons.check_rounded,
                          outlined: true,
                          onPressed: _completeSession,
                        ),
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
