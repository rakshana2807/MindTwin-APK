import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../../../../services/export/report_export_service.dart';
import '../../domain/wellness_report_model.dart';
import 'package:mindtwin_ai/features/gamification/domain/gamification_models.dart';
import 'package:mindtwin_ai/features/gamification/presentation/widgets/achievement_badges_grid.dart';
import '../widgets/activity_breakdown_chart.dart';
import '../widgets/advanced_analysis_section.dart';
import '../widgets/heart_rate_chart.dart';
import '../widgets/mood_analytics_section.dart';
import '../widgets/recommendation_card.dart';
import '../widgets/report_summary_card.dart';

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  void _showExportDialog(
    BuildContext context,
    WidgetRef ref,
    String type,
    WellnessReportModel? report,
  ) {
    if (report == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wait for the wellness report to finish loading first.'),
          backgroundColor: AppColors.warningOrange,
        ),
      );
      return;
    }

    final user = ref.read(currentUserProvider);
    final twin = ref.read(digitalTwinProvider).value;
    final garden = ref.read(gardenStateProvider).value;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.picture_as_pdf_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Expanded(child: Text('Export Wellness Report')),
          ],
        ),
        content: Text(
          'Generate a genuine $type PDF summary containing your mood check-ins, completed practices, Digital Twin metrics, and sensor summary.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              final text = ReportExportService.formatPlainSummary(
                report,
                twin: twin,
                garden: garden,
                userName: user?.fullName,
              );
              Clipboard.setData(ClipboardData(text: text));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Report summary copied to clipboard.'),
                  backgroundColor: AppColors.primary,
                ),
              );
            },
            child: const Text('Copy Summary'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                final exported = await ReportExportService.exportReportToPdf(
                  report,
                  twin: twin,
                  garden: garden,
                  userName: user?.fullName,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Saved ${exported.fileName} (${exported.byteCount} bytes)\nPath: ${exported.filePath}',
                      ),
                      duration: const Duration(seconds: 4),
                      backgroundColor: const Color(0xFF10B981),
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to export PDF: $e'),
                      backgroundColor: AppColors.errorRed,
                    ),
                  );
                }
              }
            },
            icon: const Icon(Icons.download_rounded, size: 16),
            label: const Text('Save Report'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedType = ref.watch(insightsReportTypeProvider);
    final reportAsync = ref.watch(insightsReportProvider);
    final moods = ref.watch(moodEntriesProvider);
    final twin = ref.watch(digitalTwinProvider).value;
    final activities = ref.watch(activityHistoryProvider).value ?? const [];
    final garden = ref.watch(gardenStateProvider).value;
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;

    final badges = computeDynamicBadges(
      moodCount: moods.length,
      streak: twin?.checkinStreak ?? 0,
      activityCount: activities.length,
      gardenWaters: garden?.totalWaterCount ?? 0,
      gardenXP: garden?.lifetimeGardenXP ?? 0,
    );

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        title: const Text(AppStrings.navInsights),
        actions: [
          IconButton(
            icon: Icon(Icons.picture_as_pdf_outlined, color: p.accentBlue),
            tooltip: 'Export PDF Report',
            onPressed: () => _showExportDialog(
              context,
              ref,
              selectedType,
              reportAsync.value,
            ),
          ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPad = constraints.maxWidth < 360 ? 14.0 : 20.0;
              return SingleChildScrollView(
                padding:
                    EdgeInsets.symmetric(horizontal: horizontalPad, vertical: 12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Timeframe Segmented Switcher
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: p.cardBottom,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: p.rimBorder),
                          ),
                    child: Row(
                      children: ['Daily', 'Weekly', 'Monthly'].map((type) {
                        final isSelected = selectedType == type;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () {
                              ref
                                  .read(insightsReportTypeProvider.notifier)
                                  .state = type;
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? (isDark
                                        ? AppColors.darkSurface
                                        : Colors.white)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: isSelected ? AppColors.softShadow : [],
                              ),
                              child: Text(
                                type,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? AppColors.primary
                                      : (isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  reportAsync.when(
                    data: (report) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ReportSummaryCard(report: report),
                          const SizedBox(height: 16),
                          const MoodAnalyticsSection(),
                          const SizedBox(height: 20),
                          AdvancedAnalysisSection(timeframe: selectedType),
                          const SizedBox(height: 16),
                          // Heart Rate Trend Card
                          WellnessCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      'Resting Heart Rate Rhythm',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'Range: 60-95 bpm',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                HeartRateChart(hrData: report.hrTrendData),
                              ],
                            ),
                          ),
                      const SizedBox(height: 16),
                      // Activity Steps Breakdown Card
                      WellnessCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Physical Movement & Activity',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ActivityBreakdownChart(
                              activityData: report.activityTrendData.isNotEmpty
                                  ? report.activityTrendData
                                  : const [0, 0, 0, 0, 0, 0, 0],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      RecommendationCard(
                        recommendations: report.recommendations,
                      ),
                      const SizedBox(height: 16),
                      // Achievement Badges (computed dynamically from stored milestones)
                      AchievementBadgesGrid(badges: badges),
                      const SizedBox(height: 16),
                      // Medically honest disclaimer
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkCard
                              : AppColors.secondaryLight.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'These analytics are algorithmic wellness indicators derived from physiological trends and self-reported check-ins. They are not intended for clinical diagnosis.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  );
                },
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (e, _) => Center(child: Text('Error loading insights: $e')),
              ),
            ],
          ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

