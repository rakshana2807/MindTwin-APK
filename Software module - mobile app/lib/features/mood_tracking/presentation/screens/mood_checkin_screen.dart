import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../widgets/mood_selector_grid.dart';

class MoodCheckinScreen extends ConsumerStatefulWidget {
  final String? preselectedMood;

  const MoodCheckinScreen({super.key, this.preselectedMood});

  @override
  ConsumerState<MoodCheckinScreen> createState() => _MoodCheckinScreenState();
}

class _MoodCheckinScreenState extends ConsumerState<MoodCheckinScreen> {
  late String _selectedMood;
  double _stressLevel = 4.0;
  final _notesController = TextEditingController();
  final List<String> _selectedTags = [];
  bool _isSaving = false;

  final List<String> _availableTags = [
    'Peaceful',
    'Energetic',
    'Overwhelmed',
    'Grateful',
    'Tired',
    'Restless',
    'Focused',
    'Optimistic',
    'Irritable',
    'Content',
  ];

  @override
  void initState() {
    super.initState();
    _selectedMood = widget.preselectedMood ?? 'Calm';
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _handleSave() async {
    setState(() => _isSaving = true);
    try {
      await ref.read(moodEntriesProvider.notifier).addMood(
            mood: _selectedMood,
            stressLevel: _stressLevel.round(),
            notes: _notesController.text.trim().isNotEmpty
                ? _notesController.text.trim()
                : null,
            tags: _selectedTags,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Mood check-in saved! Digital Twin & Sanctuary nourished (+10 XP).',
            ),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving check-in: $e'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        title: const Text('Mood Check-in'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.videocam_outlined, color: p.accentBlue),
            tooltip: 'Record Video Check-in',
            onPressed: () => context.push('/video-checkin'),
          ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              Text(
                'How are you feeling?',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Select the primary emotion that reflects your current state.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                key: const Key('mood_checkin_video_btn'),
                onTap: () => context.push('/video-checkin'),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(14),
                    border:
                        Border.all(color: AppColors.primary.withOpacity(0.22)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.videocam_rounded,
                          color: AppColors.primary, size: 20),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Prefer speaking freely? Record a private Video Check-in',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      TextButton(
                        key: const Key('mood_checkin_video_history_btn'),
                        onPressed: () => context.push('/video-history'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Recordings',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.primary, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              MoodSelectorGrid(
                selectedMood: _selectedMood,
                onMoodSelected: (mood) => setState(() => _selectedMood = mood),
              ),
              const SizedBox(height: 20),
              // Stress Level Slider Card
              WellnessCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Stress Level',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: _stressLevel >= 7
                                ? AppColors.errorRed.withOpacity(0.16)
                                : AppColors.secondaryLight.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_stressLevel.round()} / 10',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: _stressLevel >= 7
                                  ? AppColors.errorRed
                                  : AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Slider(
                      value: _stressLevel,
                      min: 1,
                      max: 10,
                      divisions: 9,
                      activeColor: _stressLevel >= 7
                          ? AppColors.errorRed
                          : AppColors.warningOrange,
                      inactiveColor:
                          isDark ? AppColors.darkDivider : AppColors.divider,
                      onChanged: (val) => setState(() => _stressLevel = val),
                    ),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Relaxed (1)',
                            style: TextStyle(
                                fontSize: 11, color: AppColors.textMuted)),
                        Text('Balanced (5)',
                            style: TextStyle(
                                fontSize: 11, color: AppColors.textMuted)),
                        Text('High Stress (10)',
                            style: TextStyle(
                                fontSize: 11, color: AppColors.textMuted)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Emotion Tags
              Text(
                'Emotion Tags (Optional)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _availableTags.map((tag) {
                  final isTagSelected = _selectedTags.contains(tag);
                  return FilterChip(
                    label: Text(tag),
                    selected: isTagSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedTags.add(tag);
                        } else {
                          _selectedTags.remove(tag);
                        }
                      });
                    },
                    selectedColor: AppColors.secondaryLight,
                    backgroundColor:
                        isDark ? AppColors.darkCard : Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isTagSelected ? FontWeight.bold : FontWeight.w500,
                      color: isTagSelected
                          ? AppColors.primaryDark
                          : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isTagSelected
                            ? AppColors.primary
                            : (isDark
                                ? AppColors.darkDivider
                                : AppColors.divider),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              // Notes
              CustomTextField(
                controller: _notesController,
                label: 'Personal Journal Notes (Optional)',
                hint: 'What contributed to feeling this way? Any triggers or positive moments?',
                maxLines: 3,
              ),
              const SizedBox(height: 32),
              CustomButton(
                text: 'Save Mood Entry',
                isLoading: _isSaving,
                onPressed: _handleSave,
              ),
              const SizedBox(height: 24),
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

