import 'package:flutter/material.dart';
import 'package:mindtwin_ai/core/constants/app_colors.dart';
import 'package:mindtwin_ai/features/digital_twin/domain/digital_twin_model.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';

class WeeklyProgressWidget extends StatelessWidget {
  final DigitalTwinModel twin;
  final List<MoodEntry> moods;
  final VoidCallback? onNavigateToInsights;

  const WeeklyProgressWidget({
    super.key,
    required this.twin,
    this.moods = const [],
    this.onNavigateToInsights,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    // Monday (1) to Sunday (7) of current ISO week
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    const shortLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    final days = List.generate(7, (idx) {
      final targetDay = monday.add(Duration(days: idx));
      final matching = moods.where((m) {
        return m.timestamp.year == targetDay.year &&
            m.timestamp.month == targetDay.month &&
            m.timestamp.day == targetDay.day;
      }).toList();

      double avgValence = 0.0;
      if (matching.isNotEmpty) {
        avgValence = (matching.map((m) => m.intensity).reduce((a, b) => a + b) /
                matching.length) /
            10.0;
      }

      return {
        'short': shortLabels[idx],
        'name': dayNames[idx],
        'checked': matching.isNotEmpty,
        'valence': avgValence.clamp(0.0, 1.0),
      };
    });

    final weekCheckInDays = days.where((d) => d['checked'] == true).length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'This Week',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (twin.checkinStreak > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.local_fire_department_rounded,
                              size: 14, color: Color(0xFFD97706)),
                          const SizedBox(width: 4),
                          Text(
                            '${twin.checkinStreak}d Streak',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (onNavigateToInsights != null) ...[
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: onNavigateToInsights,
                      child: const Text(
                        'Insights →',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Metric row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.edit_calendar_rounded, size: 16, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Active Check-in Days',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? AppColors.darkTextSecondary : const Color(0xFF4B5563),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$weekCheckInDays/7',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 7-day Bar chart (Expanded columns never overflow narrow devices)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: days.map((day) {
              final isChecked = day['checked'] as bool;
              final valence = day['valence'] as double;
              final height = isChecked ? 30.0 + (valence * 35.0) : 16.0;

              Color barColor;
              if (isChecked) {
                if (valence >= 0.7) {
                  barColor = const Color(0xFF10B981);
                } else if (valence >= 0.4) {
                  barColor = AppColors.primary;
                } else {
                  barColor = const Color(0xFFFBBF24);
                }
              } else {
                barColor = isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB);
              }

              return Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 22,
                      height: height,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: isChecked
                          ? const Center(
                              child: Icon(Icons.check, size: 12, color: Colors.white),
                            )
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      day['short'] as String,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isChecked ? FontWeight.bold : FontWeight.normal,
                        color: isChecked
                            ? (isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A))
                            : const Color(0xFF9CA3AF),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
