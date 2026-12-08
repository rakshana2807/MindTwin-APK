import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../domain/mood_analytics_summary.dart';

/// Categorical mood history timeline plotting each day's recorded mood
/// categories along color-coded mood rows without converting categories into
/// arbitrary numeric emotional scores.
class MoodHistoryTimelineCard extends StatefulWidget {
  final MoodAnalyticsSummary summary;

  const MoodHistoryTimelineCard({
    super.key,
    required this.summary,
  });

  @override
  State<MoodHistoryTimelineCard> createState() =>
      _MoodHistoryTimelineCardState();
}

class _MoodHistoryTimelineCardState extends State<MoodHistoryTimelineCard> {
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _syncDefaultSelectedDay();
  }

  @override
  void didUpdateWidget(covariant MoodHistoryTimelineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.summary != widget.summary) {
      _syncDefaultSelectedDay();
    }
  }

  void _syncDefaultSelectedDay() {
    final daysWithData =
        widget.summary.timelineDays.where((d) => d.hasEntries).toList();
    if (daysWithData.isEmpty) {
      _selectedDate = null;
      return;
    }
    if (_selectedDate != null &&
        daysWithData.any((d) =>
            d.date.year == _selectedDate!.year &&
            d.date.month == _selectedDate!.month &&
            d.date.day == _selectedDate!.day)) {
      return;
    }
    _selectedDate = daysWithData.last.date;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final days = widget.summary.timelineDays;
    final dateLabelFmt = DateFormat('MMM d');
    final tooltipDateFmt = DateFormat('EEE, MMM d, yyyy');
    final timeFmt = DateFormat('h:mm a');

    DailyMoodTimelineDay? selectedDay;
    if (_selectedDate != null) {
      for (final d in days) {
        if (d.date.year == _selectedDate!.year &&
            d.date.month == _selectedDate!.month &&
            d.date.day == _selectedDate!.day) {
          selectedDay = d;
          break;
        }
      }
    }

    // Collect categorical mood rows to show (standard 6 + any custom mood in records)
    final rows = List<MoodCategoryMeta>.from(MoodAnalyticsSummary.supportedMoods);
    for (final stat in widget.summary.distribution) {
      if (!rows.any(
          (r) => r.name.toLowerCase() == stat.meta.name.toLowerCase())) {
        rows.add(stat.meta);
      }
    }

    return WellnessCard(
      key: const Key('mood_history_timeline_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'Mood History Timeline',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color:
                      isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const Text(
                'Tap any day marker for details',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sticky categorical Y-axis labels (emoji + mood name)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...rows.map(
                    (meta) => SizedBox(
                      height: 32,
                      width: 82,
                      child: Row(
                        children: [
                          Text(
                            meta.emoji,
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              meta.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
              const SizedBox(width: 4),
              // Scrollable date columns
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: days.length > 8,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...rows.map((meta) {
                        final rowKey = meta.name.toLowerCase();
                        return SizedBox(
                          height: 32,
                          child: Row(
                            children: days.map((day) {
                              final matching = day.entries
                                  .where((e) =>
                                      e.mood.trim().toLowerCase() == rowKey)
                                  .toList();
                              final isSelected = _selectedDate != null &&
                                  day.date.year == _selectedDate!.year &&
                                  day.date.month == _selectedDate!.month &&
                                  day.date.day == _selectedDate!.day;
                              final colWidth = days.length <= 7 ? 38.0 : 34.0;

                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: matching.isNotEmpty || day.hasEntries
                                    ? () => setState(() => _selectedDate = day.date)
                                    : null,
                                child: Container(
                                  width: colWidth,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary.withOpacity(0.08)
                                        : Colors.transparent,
                                  ),
                                  child: matching.isEmpty
                                      ? Container(
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isDark
                                                ? AppColors.darkDivider
                                                : const Color(0xFFE5E7EB),
                                          ),
                                        )
                                      : Container(
                                          width: 22,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            color: meta.color,
                                            shape: BoxShape.circle,
                                            border: isSelected
                                                ? Border.all(
                                                    color: isDark
                                                        ? Colors.white
                                                        : AppColors.textPrimary,
                                                    width: 2,
                                                  )
                                                : null,
                                            boxShadow: [
                                              BoxShadow(
                                                color:
                                                    meta.color.withOpacity(0.32),
                                                blurRadius: 6,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: Center(
                                            child: matching.length > 1
                                                ? Text(
                                                    '${matching.length}',
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w800,
                                                      color: Colors.white,
                                                    ),
                                                  )
                                                : const Icon(
                                                    Icons.check_rounded,
                                                    size: 13,
                                                    color: Colors.white,
                                                  ),
                                          ),
                                        ),
                                ),
                              );
                            }).toList(),
                          ),
                        );
                      }),
                      // X-axis date labels
                      SizedBox(
                        height: 24,
                        child: Row(
                          children: days.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final day = entry.value;
                            final colWidth = days.length <= 7 ? 38.0 : 34.0;
                            final isSelected = _selectedDate != null &&
                                day.date.year == _selectedDate!.year &&
                                day.date.month == _selectedDate!.month &&
                                day.date.day == _selectedDate!.day;
                            final showDateLabel = days.length <= 10 ||
                                day.hasEntries ||
                                idx == 0 ||
                                idx == days.length - 1 ||
                                idx % 4 == 0;

                            return SizedBox(
                              width: colWidth,
                              child: Center(
                                child: showDateLabel
                                    ? Text(
                                        dateLabelFmt.format(day.date),
                                        maxLines: 1,
                                        overflow: TextOverflow.visible,
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: isSelected || day.hasEntries
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: isSelected
                                              ? AppColors.primary
                                              : (day.hasEntries
                                                  ? (isDark
                                                      ? AppColors.darkTextPrimary
                                                      : AppColors.textSecondary)
                                                  : AppColors.textMuted),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (selectedDay != null && selectedDay.hasEntries) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('mood_timeline_tooltip'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? AppColors.darkDivider : AppColors.divider,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tooltipDateFmt.format(selectedDay.date),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...selectedDay.entries.map((e) {
                    final meta = MoodAnalyticsSummary.metaForMood(e.mood);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: meta.color.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${meta.emoji} ${meta.name}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: meta.color,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    timeFmt.format(e.timestamp),
                                    if (e.stressLevel != null)
                                      'Stress ${e.stressLevel}/10',
                                    if (e.emotionTags.isNotEmpty)
                                      e.emotionTags.take(2).join(', '),
                                  ].join(' • '),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                if (e.notes != null && e.notes!.trim().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      e.notes!.trim(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
