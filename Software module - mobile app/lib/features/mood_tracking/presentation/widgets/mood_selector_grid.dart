import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class MoodSelectorGrid extends StatelessWidget {
  final String selectedMood;
  final ValueChanged<String> onMoodSelected;

  const MoodSelectorGrid({
    super.key,
    required this.selectedMood,
    required this.onMoodSelected,
  });

  static const List<Map<String, dynamic>> moods = [
    {'label': 'Happy', 'emoji': '😊', 'color': Color(0xFFFEF3C7)},
    {'label': 'Calm', 'emoji': '😌', 'color': Color(0xFFD1FAE5)},
    {'label': 'Neutral', 'emoji': '😐', 'color': Color(0xFFF3F4F6)},
    {'label': 'Stressed', 'emoji': '😣', 'color': Color(0xFFFFEDD5)},
    {'label': 'Sad', 'emoji': '😔', 'color': Color(0xFFE0E7FF)},
    {'label': 'Anxious', 'emoji': '😰', 'color': Color(0xFFFCE7F3)},
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: moods.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.05,
      ),
      itemBuilder: (context, index) {
        final m = moods[index];
        final String label = m['label'];
        final String emoji = m['emoji'];
        final isSelected = selectedMood == label;

        return GestureDetector(
          onTap: () => onMoodSelected(label),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : m['color'] as Color,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? AppColors.primary : Colors.transparent,
                width: isSelected ? 2.5 : 1,
              ),
              boxShadow: isSelected ? AppColors.glowShadow : [],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  emoji,
                  style: TextStyle(
                    fontSize: isSelected ? 34 : 30,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected
                        ? AppColors.primary
                        : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

