import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';

class WearableStatusCard extends ConsumerWidget {
  const WearableStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(wearableProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isLive = state.isConnected && !state.isDemoActive;
    final isDemo = state.isDemoActive;

    return WellnessCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isLive
                          ? AppColors.accentMint.withOpacity(0.3)
                          : AppColors.secondaryLight.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.watch_rounded,
                      size: 20,
                      color: isLive ? const Color(0xFF0D6832) : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'ESP32 Wearable Band',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (isLive)
                StatusBadge.success('Connected')
              else if (isDemo)
                StatusBadge.demo('Simulated')
              else
                StatusBadge.warning('Disconnected'),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            isLive
                ? 'Receiving live telemetry: MAX30102 (HR/SpO2), GSR (EDA), MPU6050 (Motion)'
                : isDemo
                    ? 'Transmitting simulated telemetry stream for Phase II evaluation'
                    : 'Pair your ESP32 hardware over BLE to monitor physiological state',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.battery_charging_full_rounded,
                      size: 16, color: Color(0xFF10B981)),
                  const SizedBox(width: 4),
                  Text(
                    state.latestReading?.batteryPercent != null
                        ? '${state.latestReading!.batteryPercent}%'
                        : '--%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Icon(Icons.schedule_rounded,
                      size: 14, color: AppColors.textMuted),
                  const SizedBox(width: 4),
                  Text(
                    state.latestReading != null
                        ? DateFormatter.timeAgo(state.latestReading!.timestamp)
                        : 'No telemetry',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => context.push('/wearable-scan'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(50, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  state.isConnected ? 'Manage Device' : 'Connect Device',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

