import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';
import '../../../../services/export/report_export_service.dart';
import '../../../insights/domain/mood_analytics_summary.dart';
import '../theme/child_clay_theme.dart';

class ChildInsightsScreen extends ConsumerStatefulWidget {
  const ChildInsightsScreen({super.key});

  @override
  ConsumerState<ChildInsightsScreen> createState() =>
      _ChildInsightsScreenState();
}

class _ChildInsightsScreenState extends ConsumerState<ChildInsightsScreen> {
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
          SnackBar(content: Text('Report saved: ${res.fileName}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export report: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final moods = ref.watch(moodEntriesProvider);
    final range = ref.watch(moodAnalyticsRangeProvider);
    final reportAsync = ref.watch(insightsReportProvider);
    final activities = ref.watch(activityHistoryProvider).value ?? const [];
    final xp = ref.watch(userXpProvider);

    final now = DateTime.now();
    final filteredMoods = moods.where((m) {
      if (range == MoodAnalyticsRange.last7Days) {
        return now.difference(m.timestamp).inDays <= 7;
      }
      if (range == MoodAnalyticsRange.last30Days) {
        return now.difference(m.timestamp).inDays <= 30;
      }
      return true;
    }).toList();

    final moodCounts = <String, int>{};
    for (final m in filteredMoods) {
      moodCounts[m.mood] = (moodCounts[m.mood] ?? 0) + 1;
    }

    final trendSpots = <FlSpot>[];
    final ordered = filteredMoods.take(10).toList().reversed.toList();
    for (int i = 0; i < ordered.length; i++) {
      trendSpots.add(FlSpot(i.toDouble(), (ordered[i].stressLevel ?? 5).toDouble()));
    }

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
                          'My Mood Insights & Reports',
                          style: ChildClayText.title(19),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: MoodAnalyticsRange.values.map((r) {
                      final active = range == r;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: GestureDetector(
                            onTap: () => ref
                                .read(moodAnalyticsRangeProvider.notifier)
                                .state = r,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: active
                                    ? ChildClayColors.primaryCta
                                    : ChildClayColors.cardBg,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: active
                                      ? ChildClayColors.cyanAccent
                                      : ChildClayColors.outlineGlow
                                          .withOpacity(0.35),
                                ),
                              ),
                              child: Text(
                                r.label,
                                textAlign: TextAlign.center,
                                style: ChildClayText.label(
                                  11.5,
                                  color: active
                                      ? Colors.white
                                      : ChildClayColors.lavenderText,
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
                        ChildClayCard(
                          backgroundColor: ChildClayColors.deepPurple,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.insights_rounded,
                                size: 36,
                                color: ChildClayColors.cyanAccent,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      filteredMoods.isEmpty
                                          ? 'Start Your First Check-in!'
                                          : 'Top Mood: ${reportAsync.value?.dominantMood ?? filteredMoods.first.mood}',
                                      style: ChildClayText.title(16.5),
                                    ),
                                    Text(
                                      '${filteredMoods.length} check-ins • ${activities.length} activities • ${xp.totalXP} XP',
                                      style: ChildClayText.body(13),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (moodCounts.isNotEmpty) ...[
                          const ChildSectionHeader(title: 'Mood Mix'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: moodCounts.entries.map((e) {
                              return Chip(
                                backgroundColor: ChildClayColors.cardBg,
                                side: BorderSide(
                                  color: ChildClayColors.neonPurple
                                      .withOpacity(0.45),
                                ),
                                label: Text(
                                  '${e.key}: ${e.value}',
                                  style: ChildClayText.label(12.5),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (trendSpots.length >= 2) ...[
                          const ChildSectionHeader(
                            title: 'Feeling Intensity Trend',
                          ),
                          const SizedBox(height: 8),
                          ChildClayCard(
                            child: SizedBox(
                              height: 150,
                              child: LineChart(
                                LineChartData(
                                  minY: 1,
                                  maxY: 10,
                                  gridData: const FlGridData(show: false),
                                  titlesData: const FlTitlesData(show: false),
                                  borderData: FlBorderData(show: false),
                                  lineBarsData: [
                                    LineChartBarData(
                                      spots: trendSpots,
                                      isCurved: true,
                                      color: ChildClayColors.cyanAccent,
                                      barWidth: 3.5,
                                      dotData: const FlDotData(show: true),
                                      belowBarData: BarAreaData(
                                        show: true,
                                        color: ChildClayColors.neonPurple
                                            .withOpacity(0.22),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        const ChildSectionHeader(
                          title: 'Mindy Suggestions for You',
                        ),
                        const SizedBox(height: 8),
                        reportAsync.when(
                          loading: () => const ChildLoadingState(
                            message: 'Preparing your wellness insights...',
                          ),
                          error: (_, __) => const ChildEmptyState(
                            icon: Icons.auto_awesome_rounded,
                            title: 'Insights Growing',
                            subtitle:
                                'Keep logging check-ins so Mindy can share personalized tips!',
                          ),
                          data: (report) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final rec in report.recommendations.take(4)) ...[
                                ChildClayCard(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 18,
                                        color: ChildClayColors.cyanAccent,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          rec,
                                          style: ChildClayText.body(13.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              const SizedBox(height: 6),
                              ChildClayButton(
                                label: _exporting
                                    ? 'Creating PDF...'
                                    : 'Save PDF Wellness Report',
                                icon: Icons.picture_as_pdf_rounded,
                                onPressed: _exporting ? null : _exportPdf,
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
