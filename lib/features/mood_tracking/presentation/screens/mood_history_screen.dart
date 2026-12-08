import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../../../video_checkins/domain/video_checkin_model.dart';
import '../../domain/mood_entry_model.dart';
import '../widgets/mood_trend_chart.dart';

class MoodHistoryScreen extends ConsumerStatefulWidget {
  const MoodHistoryScreen({super.key});

  @override
  ConsumerState<MoodHistoryScreen> createState() => _MoodHistoryScreenState();
}

class _MoodHistoryScreenState extends ConsumerState<MoodHistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<MoodEntry> _filterEntries(List<MoodEntry> entries, int tabIndex) {
    final now = DateTime.now();
    if (tabIndex == 0) {
      // Today
      return entries.where((e) {
        return e.timestamp.year == now.year &&
            e.timestamp.month == now.month &&
            e.timestamp.day == now.day;
      }).toList();
    } else if (tabIndex == 1) {
      // Weekly (Past 7 days)
      final weekAgo = now.subtract(const Duration(days: 7));
      return entries.where((e) => e.timestamp.isAfter(weekAgo)).toList();
    } else {
      // Monthly (Past 30 days)
      final monthAgo = now.subtract(const Duration(days: 30));
      return entries.where((e) => e.timestamp.isAfter(monthAgo)).toList();
    }
  }

  Map<String, dynamic> _computePeriodSummary(List<MoodEntry> entries) {
    if (entries.isEmpty) {
      return {
        'count': 0,
        'dominant': '--',
        'avgIntensity': '--',
        'avgStress': '--',
      };
    }
    final freq = <String, int>{};
    double intensitySum = 0;
    double stressSum = 0;
    int stressCount = 0;
    for (final e in entries) {
      freq[e.mood] = (freq[e.mood] ?? 0) + 1;
      intensitySum += e.intensity;
      if (e.stressLevel != null) {
        stressSum += e.stressLevel!;
        stressCount++;
      }
    }
    final dominant = freq.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final avgIntensity = (intensitySum / entries.length).toStringAsFixed(1);
    final avgStress = stressCount > 0
        ? (stressSum / stressCount).toStringAsFixed(1)
        : '--';
    return {
      'count': entries.length,
      'dominant': dominant,
      'avgIntensity': '$avgIntensity/10',
      'avgStress': avgStress == '--' ? '--' : '$avgStress/10',
    };
  }

  @override
  Widget build(BuildContext context) {
    final allMoods = ref.watch(moodEntriesProvider);
    final allVideos = ref.watch(videoCheckinsProvider);
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;
    final filtered = _filterEntries(allMoods, _tabController.index);
    final now = DateTime.now();
    final filteredVideos = allVideos.where((v) {
      if (_tabController.index == 0) {
        return v.timestamp.year == now.year &&
            v.timestamp.month == now.month &&
            v.timestamp.day == now.day;
      } else if (_tabController.index == 1) {
        return v.timestamp.isAfter(now.subtract(const Duration(days: 7)));
      }
      return v.timestamp.isAfter(now.subtract(const Duration(days: 30)));
    }).toList();
    final summary = _computePeriodSummary(filtered);
    final periodLabel = _tabController.index == 0
        ? 'Today'
        : _tabController.index == 1
            ? 'Weekly'
            : 'Monthly';

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        title: const Text('Mood History'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.video_library_outlined, color: p.accentBlue),
            tooltip: 'Video Check-ins',
            onPressed: () => context.push('/video-history'),
          ),
          IconButton(
            icon: Icon(Icons.add_rounded, color: p.accentBlue),
            onPressed: () => context.push('/mood-checkin'),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textMuted,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(text: 'Today'),
            Tab(text: 'Weekly'),
            Tab(text: 'Monthly'),
          ],
          onTap: (_) => setState(() {}),
        ),
      ),
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              // Period Summary Strip
              WellnessCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                margin: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$periodLabel Summary',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildSummaryMetric(
                            'Check-ins',
                            '${summary['count']}',
                            isDark,
                          ),
                        ),
                        Expanded(
                          child: _buildSummaryMetric(
                            'Top Mood',
                            '${summary['dominant']}',
                            isDark,
                          ),
                        ),
                        Expanded(
                          child: _buildSummaryMetric(
                            'Avg Stress',
                            '${summary['avgStress']}',
                            isDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              WellnessCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '$periodLabel Emotional Balance Trend',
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
                        const Text(
                          'Scale 1-10',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    MoodTrendChart(entries: filtered),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Logged Entries (${filtered.length})',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _buildEntriesList(
                filtered,
                isDark,
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Video Reflections (${filteredVideos.length})',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => context.push('/video-checkin'),
                    icon: const Icon(Icons.videocam_outlined, size: 17),
                    label: const Text('Record'),
                  ),
                  TextButton(
                    onPressed: () => context.push('/video-history'),
                    child: const Text('View All'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (filteredVideos.isNotEmpty)
                ...filteredVideos.map((VideoCheckinRecord v) => WellnessCard(
                      margin: const EdgeInsets.only(bottom: 10),
                      onTap: () => context.push('/video-detail/${v.id}'),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.videocam_rounded,
                                color: AppColors.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  v.mood != null
                                      ? 'Video • ${v.mood} (${v.formattedDuration})'
                                      : 'Video Reflection (${v.formattedDuration})',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  DateFormatter.formatDateTime(v.timestamp),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded,
                              color: AppColors.textMuted),
                        ],
                      ),
                    ))
              else
                const WellnessCard(
                  padding: EdgeInsets.all(14),
                    child: Text(
                      'No saved video check-ins in this period yet. Tap Record to capture one anytime.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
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

  Widget _buildEntriesList(List<MoodEntry> entries, bool isDark) {
    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              const Icon(
                Icons.calendar_today_rounded,
                size: 40,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: 12),
              const Text(
                'No mood entries in this timeframe.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => context.push('/mood-checkin'),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Check-in Now'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        return Dismissible(
          key: Key(entry.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(
              color: AppColors.errorRed,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.delete_outline, color: Colors.white),
          ),
          confirmDismiss: (dir) async {
            return await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Delete Check-in?'),
                content: const Text(
                  'Are you sure you want to delete this recorded entry?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => ctx.pop(false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => ctx.pop(true),
                    child: const Text(
                      'Delete',
                      style: TextStyle(color: AppColors.errorRed),
                    ),
                  ),
                ],
              ),
            );
          },
          onDismissed: (_) {
            ref.read(moodEntriesProvider.notifier).deleteMood(entry.id);
          },
          child: WellnessCard(
            margin: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            _getEmoji(entry.mood),
                            style: const TextStyle(fontSize: 24),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.mood,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  DateFormatter.formatDateTime(entry.timestamp),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (entry.stressLevel != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: (entry.stressLevel! >= 7
                                  ? AppColors.errorRed
                                  : AppColors.warningOrange)
                              .withOpacity(0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Stress ${entry.stressLevel}/10',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: entry.stressLevel! >= 7
                                ? AppColors.errorRed
                                : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (entry.notes != null && entry.notes!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    entry.notes!,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (entry.emotionTags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: entry.emotionTags.map((tag) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurface
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          tag,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSummaryMetric(String label, String value, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  String _getEmoji(String mood) {
    switch (mood.toLowerCase()) {
      case 'happy':
        return '😊';
      case 'calm':
        return '😌';
      case 'neutral':
        return '😐';
      case 'stressed':
        return '😣';
      case 'sad':
        return '😔';
      case 'anxious':
        return '😰';
      default:
        return '🌿';
    }
  }
}

