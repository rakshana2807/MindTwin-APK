import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';
import '../theme/senior_colors.dart';
import '../theme/senior_text_styles.dart';
import '../widgets/senior_widgets.dart';

class SeniorMoodCheckinScreen extends ConsumerStatefulWidget {
  final String? preselectedMood;

  const SeniorMoodCheckinScreen({super.key, this.preselectedMood});

  @override
  ConsumerState<SeniorMoodCheckinScreen> createState() =>
      _SeniorMoodCheckinScreenState();
}

class _SeniorMoodCheckinScreenState
    extends ConsumerState<SeniorMoodCheckinScreen> {
  final TextEditingController _journalController = TextEditingController();
  String? _selectedMood;
  int _intensity = 4;
  bool _saving = false;
  bool _saved = false;
  String? _error;

  static const _moods = [
    (label: 'Peaceful', emoji: '😌'),
    (label: 'Happy', emoji: '😊'),
    (label: 'Grateful', emoji: '🙏'),
    (label: 'Tired', emoji: '😴'),
    (label: 'Sad', emoji: '😔'),
    (label: 'Worried', emoji: '😟'),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.preselectedMood != null &&
        widget.preselectedMood!.trim().isNotEmpty) {
      _selectedMood = widget.preselectedMood!.trim();
    }
  }

  @override
  void dispose() {
    _journalController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final mood = _selectedMood;
    if (mood == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final note = _journalController.text.trim();
      await ref.read(moodEntriesProvider.notifier).addMood(
            mood: mood,
            stressLevel: _intensity,
            notes: note.isNotEmpty ? note : null,
            tags: [mood, 'senior_checkin'],
          );
      if (mounted) {
        setState(() {
          _saving = false;
          _saved = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Unable to save right now. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SeniorAppBar(title: 'Mood Check-in'),
                  const SizedBox(height: 18),
                  if (_saved)
                    SeniorClayCard(
                      backgroundColor: SeniorColors.lightOrangeSurface,
                      borderColor: SeniorColors.secondaryBorder,
                      child: Column(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 54,
                            color: SeniorColors.primaryOrange,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Check-in Saved!',
                            style: SeniorTextStyles.heading(22),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Your $_selectedMood check-in is saved to your Mood History and Wellness Insights.',
                            textAlign: TextAlign.center,
                            style: SeniorTextStyles.body(15.5),
                          ),
                          const SizedBox(height: 18),
                          SeniorPrimaryButton(
                            label: 'View Mood History',
                            icon: Icons.history_rounded,
                            onPressed: () =>
                                context.pushReplacement('/mood-history'),
                          ),
                          const SizedBox(height: 10),
                          SeniorPrimaryButton(
                            label: 'Return Home',
                            outlined: true,
                            onPressed: () => context.go('/home'),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    SeniorClayCard(
                      backgroundColor: SeniorColors.lightOrangeSurface,
                      borderColor: SeniorColors.secondaryBorder,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.wb_sunny_rounded,
                            size: 32,
                            color: SeniorColors.primaryOrange,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'How are you feeling today? Tap a button below.',
                              style: SeniorTextStyles.title(16.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.65,
                      children: _moods.map((m) {
                        final sel = _selectedMood == m.label;
                        return SeniorClayCard(
                          key: Key('senior_mood_${m.label}'),
                          backgroundColor: sel
                              ? SeniorColors.primaryOrange
                              : SeniorColors.whiteCard,
                          borderColor: sel
                              ? SeniorColors.deepOrange
                              : SeniorColors.border,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          onTap: () => setState(() => _selectedMood = m.label),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(m.emoji, style: const TextStyle(fontSize: 28)),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  m.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SeniorTextStyles.title(
                                    16,
                                    color: sel
                                        ? Colors.white
                                        : SeniorColors.primaryText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    SeniorClayCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Feeling Strength',
                                style: SeniorTextStyles.title(16),
                              ),
                              Text(
                                '$_intensity / 10',
                                style: SeniorTextStyles.label(16),
                              ),
                            ],
                          ),
                          Slider(
                            value: _intensity.toDouble(),
                            min: 1,
                            max: 10,
                            divisions: 9,
                            activeColor: SeniorColors.primaryOrange,
                            onChanged: (v) =>
                                setState(() => _intensity = v.round()),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _journalController,
                      maxLines: 3,
                      style: SeniorTextStyles.body(
                        15.5,
                        color: SeniorColors.primaryText,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Optional note about your day...',
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        style: SeniorTextStyles.label(
                          14,
                          color: SeniorColors.deepOrange,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SeniorPrimaryButton(
                      key: const Key('senior_save_mood_btn'),
                      label: _saving ? 'Saving...' : 'Save Check-in',
                      icon: Icons.check_rounded,
                      onPressed:
                          (_selectedMood == null || _saving) ? null : _submit,
                    ),
                    const SizedBox(height: 10),
                    SeniorPrimaryButton(
                      label: 'Prefer Video Check-in?',
                      icon: Icons.videocam_rounded,
                      outlined: true,
                      onPressed: () => context.push('/video-checkin'),
                    ),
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
