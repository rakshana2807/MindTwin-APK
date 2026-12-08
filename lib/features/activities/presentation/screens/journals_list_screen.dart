import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/responsive_action_buttons.dart';
import '../../../../providers/app_providers.dart';
import '../../domain/journal_entry_model.dart';
import '../widgets/interactive/reflective_journaling_widget.dart';

/// Dedicated "Your Journals" page displaying all saved reflections for the
/// authenticated Firebase UID without adding any bottom navigation tab.
class JournalsListScreen extends ConsumerWidget {
  const JournalsListScreen({super.key});

  void _navigateBackToPractices(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/activities');
    }
  }

  Future<void> _openEditorSheet(
    BuildContext context, {
    JournalEntry? existing,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final messenger = ScaffoldMessenger.maybeOf(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final media = MediaQuery.of(sheetCtx);
        final bottomInset = media.viewInsets.bottom;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: media.size.height * 0.90),
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            existing == null ? 'New Journal Entry' : 'Edit Journal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Close',
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ReflectiveJournalingWidget(
                      existingEntry: existing,
                      standaloneMode: true,
                      onSaved: (saved) {
                        Navigator.pop(sheetCtx);
                        messenger?.showSnackBar(
                          SnackBar(
                            content: Text(
                              existing == null
                                  ? 'Saved "${saved.title}"'
                                  : 'Updated "${saved.title}"',
                            ),
                            backgroundColor: const Color(0xFF10B981),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openReadJournalSheet(
    BuildContext context,
    WidgetRef ref,
    JournalEntry entry,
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
        final screenHeight = MediaQuery.sizeOf(sheetCtx).height;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: screenHeight * 0.85),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.white : Colors.black)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            entry.title,
                            maxLines: 3,
                            softWrap: true,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 19,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        key: Key('journal_reader_close_${entry.id}'),
                        tooltip: 'Close',
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(sheetCtx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              IcyFrostBadge(
                                icon: Icons.calendar_today_rounded,
                                label:
                                    DateFormatter.formatDateTime(entry.createdAt),
                              ),
                              if (entry.wasEdited)
                                IcyFrostBadge(
                                  icon: Icons.edit_rounded,
                                  label:
                                      'Updated ${DateFormatter.timeAgo(entry.updatedAt)}',
                                ),
                              if (entry.moodTag != null &&
                                  entry.moodTag!.isNotEmpty)
                                IcyFrostBadge(
                                  icon: Icons.mood_rounded,
                                  label: entry.moodTag!,
                                ),
                            ],
                          ),
                          if (entry.promptUsed != null &&
                              entry.promptUsed!.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: p.accentBlue.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                entry.promptUsed!,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontStyle: FontStyle.italic,
                                  color: p.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Text(
                            entry.content,
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.55,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Divider(
                    height: 1,
                    color: (isDark ? Colors.white : Colors.black)
                        .withValues(alpha: 0.08),
                  ),
                  const SizedBox(height: 16),
                  ResponsiveActionButtons(
                    stackPrimaryFirst: true,
                    minHeight: 48,
                    actions: [
                      ResponsiveActionButtonSpec(
                        key: Key('journal_reader_delete_${entry.id}'),
                        label: 'Delete',
                        icon: Icons.delete_outline_rounded,
                        foregroundColor: AppColors.errorRed,
                        variant: ResponsiveButtonVariant.outlined,
                        onPressed: () async {
                          Navigator.pop(sheetCtx);
                          await _confirmDelete(context, ref, entry);
                        },
                      ),
                      ResponsiveActionButtonSpec(
                        key: Key('journal_reader_edit_${entry.id}'),
                        label: 'Edit Journal',
                        icon: Icons.edit_rounded,
                        variant: ResponsiveButtonVariant.primary,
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

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    JournalEntry entry,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Journal?'),
        content: Text(
          'Permanently delete "${entry.title}"? This removes it from your private journal archive.',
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
                key: const Key('confirm_delete_journal_btn'),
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
      await ref.read(journalsProvider.notifier).deleteEntry(entry.id);
      messenger?.showSnackBar(
        SnackBar(content: Text('Deleted "${entry.title}".')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final journalsAsync = ref.watch(journalsProvider);

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          key: const Key('journals_back_btn'),
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => _navigateBackToPractices(context),
        ),
        title: Text(
          'Your Journals',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              key: const Key('new_journal_btn'),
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
              child: journalsAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.all(20),
                  child: IcyEmptyStateCard(
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load journals',
                    message: err.toString(),
                    action: ElevatedButton(
                      onPressed: () =>
                          ref.read(journalsProvider.notifier).load(),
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
                          key: const Key('journals_empty_state'),
                          icon: Icons.menu_book_rounded,
                          title: 'No Journals Yet',
                          message:
                              'Write a private reflection to capture thoughts, clarity, and daily moments. Your entries stay isolated under your personal account.',
                          action: ElevatedButton.icon(
                            onPressed: () => _openEditorSheet(context),
                            icon: const Icon(Icons.edit_note_rounded),
                            label: const Text('Write Your First Journal'),
                          ),
                        ),
                      ],
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (itemCtx, idx) {
                      final entry = entries[idx];
                      return IcyNeumorphicCard(
                        key: Key('journal_card_${entry.id}'),
                        onTap: () =>
                            _openReadJournalSheet(context, ref, entry),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color:
                                        p.accentBlue.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.menu_book_rounded,
                                    size: 20,
                                    color: p.accentBlue,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        entry.wasEdited
                                            ? 'Updated ${DateFormatter.formatDateTime(entry.updatedAt)}'
                                            : DateFormatter.formatDateTime(
                                                entry.createdAt),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: p.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (entry.moodTag != null &&
                                    entry.moodTag!.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: IcyFrostBadge(label: entry.moodTag!),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              entry.preview,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.42,
                                color: p.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                                TextButton.icon(
                                  onPressed: () => _openReadJournalSheet(
                                      context, ref, entry),
                                  icon: const Icon(Icons.visibility_outlined,
                                      size: 16),
                                  label: const Text('Read'),
                                ),
                                TextButton.icon(
                                  key: Key('edit_journal_${entry.id}'),
                                  onPressed: () => _openEditorSheet(
                                    context,
                                    existing: entry,
                                  ),
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 16),
                                  label: const Text('Edit'),
                                ),
                                TextButton.icon(
                                  key: Key('delete_journal_${entry.id}'),
                                  onPressed: () =>
                                      _confirmDelete(context, ref, entry),
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      size: 16, color: AppColors.errorRed),
                                  label: const Text(
                                    'Delete',
                                    style: TextStyle(color: AppColors.errorRed),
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
