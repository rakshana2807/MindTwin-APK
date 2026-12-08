import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../providers/app_providers.dart';
import '../../domain/reframe_entry_model.dart';
import '../widgets/interactive/constructive_reframe_widget.dart';
import '../widgets/interactive/game_hud_widgets.dart';

/// Dedicated "Your Reframes" page showing all cognitive reframes owned by
/// the authenticated Firebase UID without any bottom navigation entry.
class ReframesListScreen extends ConsumerWidget {
  const ReframesListScreen({super.key});

  void _navigateBackToPractices(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/activities');
    }
  }

  Future<void> _openEditorSheet(
    BuildContext context, {
    ReframeEntry? existing,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        existing == null
                            ? 'New Constructive Reframe'
                            : 'Edit Constructive Reframe',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(sheetCtx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ConstructiveReframeWidget(
                  existingEntry: existing,
                  standaloneMode: true,
                  onSaved: (_) {
                    Navigator.pop(sheetCtx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          existing == null
                              ? 'Constructive reframe saved.'
                              : 'Balanced reframe updated.',
                        ),
                        backgroundColor: const Color(0xFF10B981),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openViewReframeSheet(
    BuildContext context,
    WidgetRef ref,
    ReframeEntry entry,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = IcyNeumorphicPalette(isDark);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Balanced Perspective',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(sheetCtx),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      IcyFrostBadge(
                        icon: Icons.mood_rounded,
                        label: '${entry.emotion} (${entry.emotionIntensity}/10)',
                      ),
                      IcyFrostBadge(
                        icon: Icons.calendar_today_rounded,
                        label: DateFormatter.formatDateTime(entry.createdAt),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _detailBlock(
                    'Situation / Thought',
                    entry.situationOrThought,
                    p,
                  ),
                  const SizedBox(height: 10),
                  _detailBlock(
                    'Unhelpful Assumption',
                    entry.unhelpfulThought,
                    p,
                  ),
                  const SizedBox(height: 10),
                  _detailBlock(
                    'Alternative Perspective',
                    entry.alternativePerspective,
                    p,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.38),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'BALANCED REFRAME',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: Color(0xFF059669),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          entry.balancedReframe,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.45,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveActionButtons(
                    stackPrimaryFirst: true,
                    actions: [
                      ResponsiveActionButtonSpec(
                        label: 'Delete',
                        icon: Icons.delete_outline_rounded,
                        foregroundColor: AppColors.errorRed,
                        variant: ResponsiveButtonVariant.outlined,
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          _confirmDelete(context, ref, entry);
                        },
                      ),
                      ResponsiveActionButtonSpec(
                        label: 'Edit Reframe',
                        icon: Icons.edit_rounded,
                        variant: ResponsiveButtonVariant.emerald,
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          _openEditorSheet(context, existing: entry);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _detailBlock(String title, String body, IcyNeumorphicPalette p) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.accentBlue.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: p.accentBlue,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ReframeEntry entry,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Reframe?'),
        content: const Text(
          'Permanently remove this constructive reframe from your personal archive?',
        ),
        actions: [
          ResponsiveDialogActions(
            actions: [
              ResponsiveActionButtonSpec(
                label: 'Cancel',
                variant: ResponsiveButtonVariant.text,
                onPressed: () => Navigator.pop(ctx, false),
              ),
              ResponsiveActionButtonSpec(
                key: const Key('confirm_delete_reframe_btn'),
                label: 'Delete',
                variant: ResponsiveButtonVariant.destructive,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ],
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(reframesProvider.notifier).deleteEntry(entry.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reframe deleted.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final reframesAsync = ref.watch(reframesProvider);

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          key: const Key('reframes_back_btn'),
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => _navigateBackToPractices(context),
        ),
        title: Text(
          'Your Reframes',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              key: const Key('new_reframe_btn'),
              onPressed: () => _openEditorSheet(context),
              icon: Icon(Icons.add_rounded, color: p.accentBlue),
              label: Text(
                'New',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: p.accentBlue,
                ),
              ),
            ),
          ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: reframesAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.all(20),
                  child: IcyEmptyStateCard(
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load reframes',
                    message: err.toString(),
                    action: ElevatedButton(
                      onPressed: () =>
                          ref.read(reframesProvider.notifier).load(),
                      child: const Text('Retry'),
                    ),
                  ),
                ),
                data: (entries) {
                  if (entries.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        IcyEmptyStateCard(
                          key: const Key('reframes_empty_state'),
                          icon: Icons.psychology_rounded,
                          title: 'No Reframes Yet',
                          message:
                              'Turn heavy moments into grounded, balanced perspectives. Saved reframes belong strictly to your personal account.',
                          action: ElevatedButton.icon(
                            onPressed: () => _openEditorSheet(context),
                            icon: const Icon(Icons.psychology_rounded),
                            label: const Text('Create First Reframe'),
                          ),
                        ),
                      ],
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) {
                      final entry = entries[idx];
                      return IcyNeumorphicCard(
                        key: Key('reframe_card_${entry.id}'),
                        onTap: () => _openViewReframeSheet(context, ref, entry),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: IcyFrostBadge(
                                    icon: Icons.mood_rounded,
                                    label:
                                        '${entry.emotion} • ${entry.emotionIntensity}/10',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  DateFormatter.formatDate(entry.createdAt),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: p.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              entry.situationOrThought,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Alternative: ${entry.alternativePerspective}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: p.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981)
                                    .withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFF10B981)
                                      .withValues(alpha: 0.30),
                                ),
                              ),
                              child: Text(
                                entry.balancedReframe,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                alignment: WrapAlignment.end,
                                children: [
                                  TextButton.icon(
                                    onPressed: () => _openViewReframeSheet(
                                        context, ref, entry),
                                    icon: const Icon(Icons.visibility_outlined,
                                        size: 16),
                                    label: const Text(
                                      'View',
                                      maxLines: 1,
                                      softWrap: false,
                                    ),
                                  ),
                                  TextButton.icon(
                                    key: Key('edit_reframe_${entry.id}'),
                                    onPressed: () => _openEditorSheet(
                                      context,
                                      existing: entry,
                                    ),
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 16),
                                    label: const Text(
                                      'Edit',
                                      maxLines: 1,
                                      softWrap: false,
                                    ),
                                  ),
                                  TextButton.icon(
                                    key: Key('delete_reframe_${entry.id}'),
                                    onPressed: () =>
                                        _confirmDelete(context, ref, entry),
                                    icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 16,
                                        color: AppColors.errorRed),
                                    label: const Text(
                                      'Delete',
                                      maxLines: 1,
                                      softWrap: false,
                                      style:
                                          TextStyle(color: AppColors.errorRed),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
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
