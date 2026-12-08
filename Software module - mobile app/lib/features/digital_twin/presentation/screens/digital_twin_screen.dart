import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../widgets/baseline_sync_card.dart';
import '../widgets/circular_twin_painter.dart';
import '../widgets/twin_3d_viewer_widget.dart';
import '../widgets/twin_avatar_portrait.dart';
import '../widgets/twin_metric_card.dart';

class DigitalTwinScreen extends ConsumerStatefulWidget {
  const DigitalTwinScreen({super.key});

  @override
  ConsumerState<DigitalTwinScreen> createState() => _DigitalTwinScreenState();
}

class _DigitalTwinScreenState extends ConsumerState<DigitalTwinScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final charPref = ref.watch(characterPreferenceProvider);
    final xpSummary = ref.watch(userXpProvider);
    final twinAsync = ref.watch(digitalTwinProvider);
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        title: const Text(AppStrings.digitalTwinTitle),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: p.accentBlue),
            tooltip: 'Sync Twin',
            onPressed: () {
              ref.read(digitalTwinProvider.notifier).refresh();
            },
          ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: twinAsync.when(
            data: (twin) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                  // Personalized Twin Identity Card (Gender Avatar + Age + XP)
                  WellnessCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        TwinAvatarPortrait(
                          appearance: charPref,
                          size: 64,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.fullName.isNotEmpty == true
                                    ? '${user!.fullName}\'s Digital Twin'
                                    : 'My Digital Wellness Twin',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    '${user?.gender?.twinLabel ?? TwinAvatarPortrait.semanticLabelForAppearance(charPref)} • Age ${user?.age ?? '--'}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '✨ ${xpSummary.totalXP} XP • Level ${xpSummary.levelInfo.level} (${xpSummary.levelInfo.title})',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Prominent Realistic 3D Digital Twin Hero Showcase
                  WellnessCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Twin3DViewerWidget(
                          appearance: charPref,
                          moodLabel: twin.resilienceIndex >= 0.72
                              ? 'happy'
                              : (twin.resilienceIndex >= 0.45
                                  ? 'calm'
                                  : 'stressed'),
                          stage: xpSummary.levelInfo.level.clamp(1, 4),
                          auraColor: AppColors.primary,
                          height: 340,
                          initialFraming: 'upper',
                          showDetailedControls: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Circular Twin Visualizer Card
                  WellnessCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        SizedBox(
                          width: 220,
                          height: 220,
                          child: AnimatedBuilder(
                            animation: _animController,
                            builder: (context, _) {
                              return CustomPaint(
                                painter: CircularTwinPainter(
                                  resilienceIndex: twin.resilienceIndex,
                                  recoveryBalance: twin.recoveryBalance,
                                  autonomicStability: twin.autonomicStability,
                                  animationProgress: _animController.value,
                                  isDark: isDark,
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${(twin.resilienceIndex * 100).toInt()}%',
                                        style: TextStyle(
                                          fontSize: 34,
                                          fontWeight: FontWeight.w900,
                                          color: isDark
                                              ? AppColors.darkTextPrimary
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        'Resilience Score',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 20),
                        // Legend
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildLegendItem('Resilience', AppColors.primary),
                            _buildLegendItem('Autonomic', AppColors.accentMintDark),
                            _buildLegendItem('Recovery', AppColors.warningOrange),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Metric Grid
                  Row(
                    children: [
                      Expanded(
                        child: TwinMetricCard(
                          title: 'Autonomic Balance',
                          value: '${(twin.autonomicStability * 100).toInt()}%',
                          subtitle: 'EDA & HR harmony',
                          icon: Icons.waves_rounded,
                          color: AppColors.accentMintDark,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TwinMetricCard(
                          title: 'Recovery State',
                          value: '${(twin.recoveryBalance * 100).toInt()}%',
                          subtitle: 'Circadian renewal',
                          icon: Icons.bedtime_rounded,
                          color: AppColors.warningOrange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  BaselineSyncCard(twin: twin),
                  const SizedBox(height: 16),
                  // AI Generated Wellness Insights
                  Text(
                    'AI-Generated Wellness Insights',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...twin.wellnessInsights.map((insight) {
                    return WellnessCard(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.secondaryLight.withOpacity(0.5),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 16,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              insight,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 28),
                      ],
                    ),
                  ),
                ),
              );
            },
            loading: () => Center(
              child: CircularProgressIndicator(color: p.accentBlue),
            ),
            error: (e, _) => Center(
              child: Text('Error loading Digital Twin: $e'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

