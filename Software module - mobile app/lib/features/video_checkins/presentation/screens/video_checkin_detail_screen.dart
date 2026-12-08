import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../../domain/video_checkin_model.dart';
import '../widgets/video_player_box.dart';

class VideoCheckinDetailScreen extends ConsumerWidget {
  final String checkinId;

  const VideoCheckinDetailScreen({
    super.key,
    required this.checkinId,
  });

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
          'This removes the recording from your private Storage and removes its check-in entry.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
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
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checkins = ref.watch(videoCheckinsProvider);
    final match = checkins.where((v) => v.id == checkinId).toList();
    final record = match.isNotEmpty ? match.first : null;
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;

    if (record == null) {
      return Scaffold(
        backgroundColor: p.canvasMid,
        appBar: AppBar(
          backgroundColor: p.canvasMid.withValues(alpha: 0.92),
          surfaceTintColor: Colors.transparent,
          title: const Text('Video Check-in'),
        ),
        body: const IcyNeumorphicBackdrop(
          child: Center(
            child: Text('This video check-in entry could not be found.'),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        title: const Text('Check-in Details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            key: const Key('video_detail_delete_btn'),
            icon: const Icon(Icons.delete_outline_rounded,
                color: AppColors.errorRed),
            onPressed: () => _confirmDelete(context, ref, record),
          ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
              VideoPlayerBox(
                localFilePath: record.localFilePath,
                storagePath: record.storagePath,
                ownerUid: record.userId,
                audioEnabled: record.audioEnabled,
                height: 260,
              ),
              const SizedBox(height: 14),
              WellnessCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            record.mood != null
                                ? '${record.mood} Reflection'
                                : 'Private Video Check-in',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          record.formattedDuration,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormatter.formatDateTime(record.timestamp),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Chip(label: Text(record.uploadStatus.label)),
                        if (record.stressLevel != null)
                          Chip(
                            label: Text(
                                'Self-reported Stress ${record.stressLevel}/10'),
                          ),
                        ...record.tags.map((t) => Chip(label: Text(t))),
                      ],
                    ),
                    if (record.uploadStatus == VideoUploadStatus.uploadFailed ||
                        record.uploadStatus ==
                            VideoUploadStatus.pendingUpload) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => ref
                            .read(videoCheckinsProvider.notifier)
                            .retryUpload(record),
                        icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                        label: const Text('Retry Private Cloud Upload'),
                      ),
                    ],
                  ],
                ),
              ),
              if (record.writtenReflection != null &&
                  record.writtenReflection!.isNotEmpty) ...[
                const SizedBox(height: 12),
                WellnessCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Written Reflection',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        record.writtenReflection!,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (record.permittedTranscript != null) ...[
                const SizedBox(height: 12),
                WellnessCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Consented Speech Transcript',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        record.permittedTranscript!,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight.withOpacity(0.28),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Privacy reminder: Videos are stored under your authenticated UID only and are never analyzed visually for clinical conditions.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
