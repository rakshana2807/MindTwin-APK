import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/app_providers.dart';
import '../../../garden/domain/garden_models.dart';
import '../../../garden/presentation/widgets/garden_3d_scene_widget.dart';
import '../theme/child_clay_theme.dart';

class ChildDigitalGardenScreen extends ConsumerStatefulWidget {
  const ChildDigitalGardenScreen({super.key});

  @override
  ConsumerState<ChildDigitalGardenScreen> createState() =>
      _ChildDigitalGardenScreenState();
}

class _ChildDigitalGardenScreenState
    extends ConsumerState<ChildDigitalGardenScreen> {
  GardenPlant? _selectedPlant;
  GardenDecoration? _selectedDecoration;
  String? _wateringPlantId;
  bool _isEditMode = false;

  Future<void> _waterSelected() async {
    final garden = ref.read(gardenStateProvider).value;
    if (garden == null || garden.plants.isEmpty) return;
    final target = _selectedPlant ?? garden.plants.first;
    setState(() => _wateringPlantId = target.id);
    await ref.read(gardenStateProvider.notifier).waterPlant(target.id);
    if (mounted) {
      setState(() => _wateringPlantId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Watered ${target.name}! 💧✨')),
      );
    }
  }

  Future<void> _openPlantSeedDialog() async {
    final picked = await showDialog<PlantType>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChildClayColors.cardBg,
        title: Text('Plant a Magic Seed 🌱', style: ChildClayText.title(18)),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: PlantType.values.map((t) {
            return ActionChip(
              backgroundColor: ChildClayColors.deepPurple,
              label: Text(
                t.name[0].toUpperCase() + t.name.substring(1),
                style: ChildClayText.label(13),
              ),
              onPressed: () => Navigator.pop(ctx, t),
            );
          }).toList(),
        ),
      ),
    );
    if (picked == null) return;
    final garden = ref.read(gardenStateProvider).value;
    final count = garden?.plants.length ?? 0;
    final x = 22.0 + ((count * 17) % 56);
    final y = 32.0 + ((count * 13) % 40);
    await ref.read(gardenStateProvider.notifier).plantSeed(picked, x, y);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Planted ${picked.name}! 🌱')),
      );
    }
  }

  Future<void> _openAddDecorationDialog() async {
    final picked = await showDialog<DecorationType>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChildClayColors.cardBg,
        title: Text('Add Decoration ✨', style: ChildClayText.title(18)),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: DecorationType.values.map((d) {
            return ActionChip(
              backgroundColor: ChildClayColors.deepPurple,
              label: Text(
                d.name[0].toUpperCase() + d.name.substring(1),
                style: ChildClayText.label(13),
              ),
              onPressed: () => Navigator.pop(ctx, d),
            );
          }).toList(),
        ),
      ),
    );
    if (picked == null) return;
    final garden = ref.read(gardenStateProvider).value;
    final count = garden?.decorations.length ?? 0;
    final x = 26.0 + ((count * 19) % 48);
    final y = 38.0 + ((count * 15) % 36);
    await ref
        .read(gardenStateProvider.notifier)
        .placeDecoration(picked, x, y);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added ${picked.name} to your garden! ✨')),
      );
    }
  }

  Future<void> _removeSelectedDecoration() async {
    final dec = _selectedDecoration;
    if (dec == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChildClayColors.cardBg,
        title: Text('Remove ${dec.name}?', style: ChildClayText.title(18)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Remove',
              style: TextStyle(color: ChildClayColors.neonPink),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(gardenStateProvider.notifier).removeDecoration(dec.id);
      if (mounted) setState(() => _selectedDecoration = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gardenAsync = ref.watch(gardenStateProvider);
    final xp = ref.watch(userXpProvider);

    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ChildClayCard(
                    backgroundColor: ChildClayColors.deepPurple,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const ChildAssetAvatar(
                          assetPath: 'assets/child/garden_hero.png',
                          size: 46,
                          borderRadius: 16,
                          borderColor: ChildClayColors.neonPink,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Magic 3D Garden',
                                style: ChildClayText.title(17.5),
                              ),
                              Text(
                                'Level ${xp.levelInfo.level} • ${xp.totalXP} Star Dust',
                                style: ChildClayText.label(
                                  12,
                                  color: ChildClayColors.cyanAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ChildClayIconButton(
                          icon: _isEditMode
                              ? Icons.check_rounded
                              : Icons.open_with_rounded,
                          tooltip: _isEditMode ? 'Done Moving' : 'Move Objects',
                          iconColor: _isEditMode
                              ? ChildClayColors.cyanAccent
                              : ChildClayColors.lavenderText,
                          onTap: () =>
                              setState(() => _isEditMode = !_isEditMode),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: gardenAsync.when(
                      loading: () => const ChildLoadingState(
                        message: 'Growing your Magic Garden...',
                      ),
                      error: (_, __) => const ChildEmptyState(
                        icon: Icons.yard_rounded,
                        title: 'Garden Unavailable',
                        subtitle: 'Could not load your Magic Garden right now.',
                      ),
                      data: (garden) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: ChildClayColors.neonPurple
                                        .withOpacity(0.5),
                                    width: 1.5,
                                  ),
                                ),
                                child: Garden3DSceneWidget(
                                  gardenState: garden,
                                  selectedPlant: _selectedPlant,
                                  selectedDecoration: _selectedDecoration,
                                  wateringPlantId: _wateringPlantId,
                                  isEditMode: _isEditMode,
                                  onSelectPlant: (p) => setState(() {
                                    _selectedPlant = p;
                                    _selectedDecoration = null;
                                  }),
                                  onSelectDecoration: (d) => setState(() {
                                    _selectedDecoration = d;
                                    _selectedPlant = null;
                                  }),
                                  onPlaceObject: (_, __) {},
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (garden.plants.isNotEmpty)
                            SizedBox(
                              height: 68,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: garden.plants.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (_, i) {
                                  final p = garden.plants[i];
                                  final sel = _selectedPlant?.id == p.id;
                                  return ChildClayCard(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    borderRadius: 16,
                                    backgroundColor: sel
                                        ? ChildClayColors.primaryCta
                                        : ChildClayColors.cardBg,
                                    borderColor: sel
                                        ? ChildClayColors.cyanAccent
                                        : ChildClayColors.outlineGlow
                                            .withOpacity(0.35),
                                    onTap: () => setState(() {
                                      _selectedPlant = p;
                                      _selectedDecoration = null;
                                    }),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          style: ChildClayText.title(13),
                                        ),
                                        Text(
                                          'Stage ${p.growthStage} • 💧${p.waterCount}',
                                          style: ChildClayText.label(
                                            11,
                                            color: ChildClayColors.cyanAccent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          const SizedBox(height: 10),
                          ChildClayCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: ChildClayButton(
                                    label: 'Water',
                                    icon: Icons.water_drop_rounded,
                                    onPressed: garden.plants.isEmpty
                                        ? null
                                        : _waterSelected,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChildClayButton(
                                    label: 'Plant',
                                    icon: Icons.yard_rounded,
                                    primary: false,
                                    onPressed: _openPlantSeedDialog,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChildClayButton(
                                    label: _selectedDecoration != null
                                        ? 'Remove'
                                        : 'Decor',
                                    icon: _selectedDecoration != null
                                        ? Icons.delete_outline_rounded
                                        : Icons.auto_awesome_rounded,
                                    primary: false,
                                    onPressed: _selectedDecoration != null
                                        ? _removeSelectedDecoration
                                        : _openAddDecorationDialog,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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
