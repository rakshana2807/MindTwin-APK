import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../providers/app_providers.dart';
import '../../domain/child_l10n.dart';
import '../../domain/parent_contact_model.dart';
import '../theme/child_clay_theme.dart';

class ChildMyParentsScreen extends ConsumerWidget {
  const ChildMyParentsScreen({super.key});

  Future<void> _confirmAndCall(
    BuildContext context,
    ParentContact contact,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChildClayColors.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Call ${contact.name}?',
          style: ChildClayText.title(18),
        ),
        content: Text(
          '${contact.relationship} • ${contact.phoneNumber}\n\nMindy will open your phone dialer safely.',
          style: ChildClayText.body(14.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: ChildClayColors.lavenderText)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: ChildClayColors.primaryCta,
              foregroundColor: ChildClayColors.whiteText,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.call_rounded, size: 18),
            label: const Text('Call Now'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    if (!kIsWeb) {
      final status = await Permission.phone.request();
      if (!context.mounted) return;
      if (status.isPermanentlyDenied) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Phone permission is disabled. You can enable it in device settings.',
            ),
          ),
        );
      }
    }

    await Clipboard.setData(ClipboardData(text: contact.phoneNumber));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ChildClayColors.deepPurple,
        content: Text(
          'Ready to call ${contact.name} (${contact.phoneNumber}) — number copied!',
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  Future<void> _openContactForm(
    BuildContext context,
    WidgetRef ref, {
    ParentContact? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phoneNumber ?? '');
    String relation = existing?.relationship ?? 'Mom';
    const allowedRelations = ['Mom', 'Dad', 'Guardian', 'Grandparent', 'Family'];
    if (!allowedRelations.contains(relation)) relation = 'Family';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ChildClayColors.secondaryBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'Add Parent Contact' : 'Edit Parent Contact',
                style: ChildClayText.title(19),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('parent_name_field'),
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Parent Name',
                  labelStyle: const TextStyle(color: ChildClayColors.lavenderText),
                  filled: true,
                  fillColor: ChildClayColors.cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allowedRelations.map((r) {
                  final selected = relation == r;
                  return ChoiceChip(
                    label: Text(r),
                    selected: selected,
                    selectedColor: ChildClayColors.primaryCta,
                    backgroundColor: ChildClayColors.cardBg,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : ChildClayColors.lavenderText,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setModalState(() => relation = r),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('parent_phone_field'),
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Phone Number',
                  labelStyle: const TextStyle(color: ChildClayColors.lavenderText),
                  filled: true,
                  fillColor: ChildClayColors.cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              ChildClayButton(
                label: existing == null ? 'Save Parent' : 'Update Contact',
                icon: Icons.check_rounded,
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty ||
                      phoneCtrl.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
              ),
            ],
          ),
        ),
      ),
    );

    if (saved == true) {
      if (existing == null) {
        await ref.read(parentContactsProvider.notifier).addContact(
              name: nameCtrl.text,
              relationship: relation,
              phoneNumber: phoneCtrl.text,
            );
      } else {
        await ref.read(parentContactsProvider.notifier).updateContact(
              existing.copyWith(
                name: nameCtrl.text.trim(),
                relationship: relation,
                phoneNumber: phoneCtrl.text.trim(),
              ),
            );
      }
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ParentContact contact,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChildClayColors.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Remove ${contact.name}?', style: ChildClayText.title(18)),
        content: Text(
          'This removes ${contact.name} from your My Parents list.',
          style: ChildClayText.body(14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep',
                style: TextStyle(color: ChildClayColors.lavenderText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style: TextStyle(color: ChildClayColors.neonPink)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(parentContactsProvider.notifier).deleteContact(contact.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(parentContactsProvider);
    final lang = ref.watch(mindyChatProvider).selectedLanguage;
    final l10n = ChildL10n(lang);

    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ChildClayIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back',
                        onTap: () => context.pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(l10n.myParents, style: ChildClayText.title(20)),
                      ),
                      ChildClayIconButton(
                        key: const Key('add_parent_contact_btn'),
                        icon: Icons.person_add_rounded,
                        tooltip: 'Add Parent',
                        iconColor: ChildClayColors.cyanAccent,
                        backgroundColor: ChildClayColors.primaryCta,
                        onTap: () => _openContactForm(context, ref),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ChildClayCard(
                    backgroundColor: ChildClayColors.deepPurple,
                    borderColor: ChildClayColors.neonPink.withOpacity(0.45),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.family_restroom_rounded,
                          color: ChildClayColors.neonPink,
                          size: 32,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Your trusted family contacts. Tap Call whenever you want to talk to Mom, Dad, or your guardian.',
                            style: ChildClayText.body(13.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: contacts.isEmpty
                        ? Center(
                            child: ChildClayCard(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.favorite_rounded,
                                    size: 42,
                                    color: ChildClayColors.neonPink,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'No parent contacts yet',
                                    style: ChildClayText.title(17),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Add Mom, Dad, or a trusted guardian so you can reach them anytime.',
                                    textAlign: TextAlign.center,
                                    style: ChildClayText.body(13.5),
                                  ),
                                  const SizedBox(height: 14),
                                  ChildClayButton(
                                    label: 'Add Parent Contact',
                                    icon: Icons.add_rounded,
                                    onPressed: () => _openContactForm(context, ref),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: contacts.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final c = contacts[index];
                              return ChildClayCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 24,
                                          backgroundColor:
                                              ChildClayColors.deepPurple,
                                          child: Text(
                                            c.name.isNotEmpty
                                                ? c.name[0].toUpperCase()
                                                : 'P',
                                            style: ChildClayText.title(
                                              18,
                                              color: ChildClayColors.cyanAccent,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                c.name,
                                                style: ChildClayText.title(16.5),
                                              ),
                                              Text(
                                                '${c.relationship} • ${c.phoneNumber}',
                                                style: ChildClayText.body(13),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () => _openContactForm(
                                            context,
                                            ref,
                                            existing: c,
                                          ),
                                          icon: const Icon(
                                            Icons.edit_rounded,
                                            color: ChildClayColors.cyanAccent,
                                          ),
                                          tooltip: 'Edit',
                                        ),
                                        IconButton(
                                          onPressed: () =>
                                              _confirmDelete(context, ref, c),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: ChildClayColors.neonPink,
                                          ),
                                          tooltip: 'Delete',
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    ChildClayButton(
                                      label: 'Call ${c.relationship}',
                                      icon: Icons.call_rounded,
                                      onPressed: () => _confirmAndCall(context, c),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
