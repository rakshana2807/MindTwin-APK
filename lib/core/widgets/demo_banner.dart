import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class DemoBanner extends StatelessWidget {
  final VoidCallback? onSettingsTap;
  final String? customMessage;

  const DemoBanner({
    super.key,
    this.onSettingsTap,
    this.customMessage,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF2D2415), Color(0xFF231C11)]
              : const [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
        ),
        border: Border(
          bottom: BorderSide(
            color: AppColors.warningOrange.withOpacity(isDark ? 0.35 : 0.55),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.science_outlined,
            size: 16,
            color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              customMessage ??
                  'DEMO MODE: Showing simulated telemetry & mock twin models.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color:
                    isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onSettingsTap != null)
            GestureDetector(
              onTap: onSettingsTap,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  'Configure',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                    color: isDark
                        ? const Color(0xFFFBBF24)
                        : const Color(0xFF92400E),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
