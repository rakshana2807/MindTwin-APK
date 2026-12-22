import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';
import '../../../../services/export/report_export_service.dart';
import '../../../insights/domain/mood_analytics_summary.dart';
import '../theme/senior_colors.dart';
import '../theme/senior_text_styles.dart';
import '../widgets/senior_widgets.dart';

class SeniorInsightsScreen extends ConsumerWidget {
  const SeniorInsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moods = ref.watch(moodEntriesProvider);
    final range = ref.watch(moodAnalyticsRangeProvider);
    final reportAsync = ref.watch(insightsReportProvider);
    final activities = ref.watch(activityHistoryProvider).value ?? const [];

    final now = DateTime.now();
    final filtered = moods.where((m) {
      if (range == MoodAnalyticsRange.last7Days) {
        return now.difference(m.timestamp).inDays <= 7;
      }
      if (range == MoodAnalyticsRange.last30Days) {
        return now.difference(m.timestamp).inDays <= 30;
      }
      return true;
    }).toList();

    final spots = <FlSpot>[];
    final ordered = filtered.take(10).toList().reversed.toList();
    for (int i = 0; i < ordered.length; i++) {
      spots.add(FlSpot(i.toDouble(), (ordered[i].stressLevel ?? 5).toDouble()));
    }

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
                  const SeniorAppBar(title: 'Wellness Insights'),
                  const SizedBox(height: 12),
                  Row(
                    children: MoodAnalyticsRange.values.map((r) {
                      final active = range == r;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: GestureDetector(
                            onTap: () => ref
                                .read(moodAnalyticsRangeProvider.notifier)
                                .state = r,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: active
                                    ? SeniorColors.primaryOrange
                                    : SeniorColors.whiteCard,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: active
                                      ? SeniorColors.primaryOrange
                                      : SeniorColors.border,
                                ),
                              ),
                              child: Text(
                                r.label,
                                textAlign: TextAlign.center,
                                style: SeniorTextStyles.label(
                                  12.5,
                                  color: active
                                      ? Colors.white
                                      : SeniorColors.deepOrange,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: ListView(
                      children: [
                        SeniorClayCard(
                          backgroundColor: SeniorColors.lightOrangeSurface,
                          borderColor: SeniorColors.secondaryBorder,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                filtered.isEmpty
                                    ? 'Log a Mood Check-in to Begin'
                                    : 'Most Common Mood: ${reportAsync.value?.dominantMood ?? filtered.first.mood}',
                                style: SeniorTextStyles.title(18),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${filtered.length} mood check-ins • ${activities.length} activities completed',
                                style: SeniorTextStyles.body(14.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (spots.length >= 2) ...[
                          const SeniorSectionHeader(title: 'Wellness Trend'),
                          const SizedBox(height: 8),
                          SeniorClayCard(
                            child: SizedBox(
                              height: 160,
                              child: LineChart(
                                LineChartData(
                                  minY: 1,
                                  maxY: 10,
                                  gridData: const FlGridData(show: false),
                                  titlesData: const FlTitlesData(show: false),
                                  borderData: FlBorderData(show: false),
                                  lineBarsData: [
                                    LineChartBarData(
                                      spots: spots,
                                      isCurved: true,
                                      color: SeniorColors.primaryOrange,
                                      barWidth: 3.5,
                                      dotData: const FlDotData(show: true),
                                      belowBarData: BarAreaData(
                                        show: true,
                                        color: SeniorColors.lightOrangeSurface,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        const SeniorSectionHeader(
                          title: 'Personalized Recommendations',
                        ),
                        const SizedBox(height: 8),
                        reportAsync.when(
                          loading: () => const SeniorLoadingState(),
                          error: (_, __) => const SeniorEmptyState(
                            icon: Icons.insights_rounded,
                            title: 'Insights Ready Soon',
                            subtitle:
                                'Add a few mood check-ins for personalized suggestions.',
                          ),
                          data: (report) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final rec in report.recommendations.take(4)) ...[
                                SeniorClayCard(
                                  child: Text(
                                    rec,
                                    style: SeniorTextStyles.body(
                                      15,
                                      color: SeniorColors.primaryText,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              SeniorPrimaryButton(
                                label: 'Open Reports & PDF Export',
                                icon: Icons.picture_as_pdf_rounded,
                                onPressed: () =>
                                    context.push('/senior/reports'),
                              ),
                            ],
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

class SeniorReportsScreen extends ConsumerStatefulWidget {
  const SeniorReportsScreen({super.key});

  @override
  ConsumerState<SeniorReportsScreen> createState() =>
      _SeniorReportsScreenState();
}

class _SeniorReportsScreenState extends ConsumerState<SeniorReportsScreen> {
  bool _exporting = false;

  Future<void> _exportPdf() async {
    final report = ref.read(insightsReportProvider).value;
    if (report == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final user = ref.read(currentUserProvider);
      final twin = ref.read(digitalTwinProvider).value;
      final garden = ref.read(gardenStateProvider).value;
      final res = await ReportExportService.exportReportToPdf(
        report,
        twin: twin,
        garden: garden,
        userName: user?.fullName,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF saved: ${res.fileName}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(insightsReportProvider);
    final moods = ref.watch(moodEntriesProvider);
    final activities = ref.watch(activityHistoryProvider).value ?? const [];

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
                  const SeniorAppBar(title: 'Wellness Reports'),
                  const SizedBox(height: 16),
                  Expanded(
                    child: reportAsync.when(
                      loading: () => const SeniorLoadingState(),
                      error: (_, __) => const SeniorEmptyState(
                        icon: Icons.description_rounded,
                        title: 'Report Unavailable',
                        subtitle: 'Try again after logging a mood check-in.',
                      ),
                      data: (report) => ListView(
                        children: [
                          SeniorClayCard(
                            backgroundColor: SeniorColors.lightOrangeSurface,
                            borderColor: SeniorColors.secondaryBorder,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${report.type} Wellness Summary',
                                  style: SeniorTextStyles.heading(20),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Mood Check-ins: ${moods.length}\nActivities Completed: ${activities.length}\nDominant Mood: ${report.dominantMood}',
                                  style: SeniorTextStyles.body(15.5),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          SeniorPrimaryButton(
                            label: _exporting
                                ? 'Generating PDF...'
                                : 'Download PDF Report',
                            icon: Icons.picture_as_pdf_rounded,
                            onPressed: _exporting ? null : _exportPdf,
                          ),
                        ],
                      ),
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

class SeniorMoodHistoryScreen extends ConsumerWidget {
  const SeniorMoodHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moods = ref.watch(moodEntriesProvider);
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
                  const SeniorAppBar(title: 'Mood History'),
                  const SizedBox(height: 16),
                  Expanded(
                    child: moods.isEmpty
                        ? SeniorEmptyState(
                            icon: Icons.history_rounded,
                            title: 'No Mood History Yet',
                            subtitle:
                                'Your saved check-ins will appear here.',
                            actionLabel: 'Add Check-in',
                            onAction: () => context.push('/mood-checkin'),
                          )
                        : ListView.separated(
                            itemCount: moods.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final m = moods[i];
                              return SeniorClayCard(
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.favorite_rounded,
                                      color: SeniorColors.primaryOrange,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(m.mood,
                                              style: SeniorTextStyles.title(17)),
                                          if (m.notes != null &&
                                              m.notes!.trim().isNotEmpty)
                                            Text(m.notes!,
                                                style: SeniorTextStyles.body(14)),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '${m.stressLevel ?? '-'}/10',
                                      style: SeniorTextStyles.label(14),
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
