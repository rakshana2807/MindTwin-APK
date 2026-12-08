import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../../domain/video_checkin_model.dart';

class VideoCheckinHistoryScreen extends ConsumerWidget {
  const VideoCheckinHistoryScreen({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    VideoCheckinRecord record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Video Check-in?'),
        content: const Text(
          'This will permanently remove this private video recording and its check-in notes from your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: Key('confirm_delete_video_${record.id}'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.errorRed),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(videoCheckinsProvider.notifier).deleteVideoCheckin(record);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video check-in deleted.'),
          ),
        );
      }
    }
  }

  Color _statusColor(VideoUploadStatus status) {
    switch (status) {
      case VideoUploadStatus.uploaded:
        return const Color(0xFF10B981);
      case VideoUploadStatus.pendingUpload:
        return const Color(0xFF3B82F6);
      case VideoUploadStatus.uploadFailed:
        return AppColors.errorRed;
      case VideoUploadStatus.localOnlyUnconfigured:
        return AppColors.warningOrange;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checkins = ref.watch(videoCheckinsProvider);
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid,
        surfaceTintColor: Colors.transparent,
        title: const Text('Video Check-in History'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.videocam_rounded, color: p.accentBlue),
            tooltip: 'Record New Video Check-in',
            onPressed: () => context.push('/video-checkin'),
          ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: checkins.isEmpty
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: IcyNeumorphicCard(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.video_camera_front_rounded,
                          color: AppColors.primary,
                          size: 34,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No video check-ins saved yet',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Capture a private video reflection anytime. Your recordings stay isolated under your account.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: () => context.push('/video-checkin'),
                        icon: const Icon(Icons.videocam_rounded),
                        label: const Text('Record Video Check-in'),
                      ),
                    ],
                  ),
                ),
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView.builder(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    itemCount: checkins.length,
                    itemBuilder: (context, index) {
                  final item = checkins[index];
                  final badgeColor = _statusColor(item.uploadStatus);
                  return WellnessCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    onTap: () => context.push('/video-detail/${item.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.play_circle_fill_rounded,
                                color: AppColors.primary,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.mood != null
                                        ? '${item.mood} Reflection'
                                        : 'Video Reflection',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${DateFormatter.formatDateTime(item.timestamp)} • ${item.formattedDuration}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: Key('delete_video_${item.id}'),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.errorRed,
                              ),
                              tooltip: 'Delete Recording',
                              onPressed: () =>
                                  _confirmDelete(context, ref, item),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: badgeColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.uploadStatus.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                            if (item.stressLevel != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryLight
                                      .withOpacity(0.45),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Stress ${item.stressLevel}/10',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            if (item.uploadStatus ==
                                    VideoUploadStatus.uploadFailed ||
                                item.uploadStatus ==
                                    VideoUploadStatus.pendingUpload)
                              InkWell(
                                onTap: () => ref
                                    .read(videoCheckinsProvider.notifier)
                                    .retryUpload(item),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'Retry Sync',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (item.writtenReflection != null &&
                            item.writtenReflection!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            item.writtenReflection!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
                ),
              ),
        ),
      ),
    );
  }
}
