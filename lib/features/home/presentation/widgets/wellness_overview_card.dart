import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';

class WellnessOverviewCard extends ConsumerWidget {
  const WellnessOverviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wearableState = ref.watch(wearableProvider);
    final moods = ref.watch(moodEntriesProvider);
    final reading = wearableState.latestReading;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final latestMood = moods.isNotEmpty ? moods.first.mood : 'No check-in';
    final isLive = wearableState.isConnected && !wearableState.isDemoActive;
    final isSimulated = reading != null && reading.isSimulated;

    return WellnessCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Vitals & Biometrics',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (isLive)
                StatusBadge.success('ESP32 Live')
              else if (isSimulated)
                StatusBadge.demo('Simulated Telemetry')
              else
                StatusBadge.warning('No Wearable'),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  context: context,
                  icon: Icons.favorite_rounded,
                  iconColor: const Color(0xFFEF4444),
                  value: reading?.heartRate != null
                      ? '${reading!.heartRate!.toInt()} bpm'
                      : '--',
                  label: 'Heart Rate',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricTile(
                  context: context,
                  icon: Icons.air_rounded,
                  iconColor: const Color(0xFF3B82F6),
                  value: reading?.spo2 != null
                      ? '${reading!.spo2!.toStringAsFixed(1)}%'
                      : '--',
                  label: 'Est. SpO2',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  context: context,
                  icon: Icons.directions_walk_rounded,
                  iconColor: const Color(0xFF10B981),
                  value: reading?.steps != null ? '${reading!.steps}' : '--',
                  label: reading?.activity ?? 'No wearable',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricTile(
                  context: context,
                  icon: Icons.sentiment_satisfied_alt_rounded,
                  iconColor: AppColors.primary,
                  value: latestMood,
                  label: 'Recent Mood',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                reading != null
                    ? 'Skin Temp: ${reading.skinTemperature?.toStringAsFixed(1) ?? "--"}°C  •  EDA: ${reading.eda?.toStringAsFixed(2) ?? "--"} µS'
                    : 'Skin Temp: --  •  EDA: --',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                reading != null
                    ? 'Updated ${DateFormatter.timeAgo(reading.timestamp)}'
                    : 'Not connected',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String value,
    required String label,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkDivider : AppColors.divider.withOpacity(0.4),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

