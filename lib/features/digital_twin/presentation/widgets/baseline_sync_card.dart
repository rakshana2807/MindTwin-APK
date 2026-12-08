import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../domain/digital_twin_model.dart';

class BaselineSyncCard extends StatelessWidget {
  final DigitalTwinModel twin;

  const BaselineSyncCard({super.key, required this.twin});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return WellnessCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Personal Baseline & Sync',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              if (twin.isBackendConnected)
                StatusBadge.success('FastAPI Sync')
              else
                StatusBadge.demo('Local Baseline'),
            ],
          ),
          const SizedBox(height: 14),
          _buildRow('Calibration Status:', twin.baselineStatus, isDark),
          const SizedBox(height: 8),
          _buildRow('Synchronization:', twin.syncStatus, isDark),
          const SizedBox(height: 8),
          _buildRow(
            'Last Sync:',
            DateFormatter.formatDateTime(twin.lastSyncTime),
            isDark,
          ),
          const SizedBox(height: 8),
          _buildRow('Circadian State:', twin.circadianPhase, isDark),
        ],
      ),
    );
  }

  Widget _buildRow(String label, String value, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

