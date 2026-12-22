import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/app_providers.dart';
import '../../../garden/domain/garden_models.dart';
import '../../../garden/presentation/widgets/garden_3d_scene_widget.dart';
import '../theme/senior_colors.dart';
import '../theme/senior_text_styles.dart';
import '../widgets/senior_widgets.dart';

class SeniorGardenScreen extends ConsumerStatefulWidget {
  const SeniorGardenScreen({super.key});

  @override
  ConsumerState<SeniorGardenScreen> createState() => _SeniorGardenScreenState();
}

class _SeniorGardenScreenState extends ConsumerState<SeniorGardenScreen> {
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
        SnackBar(content: Text('Watered ${target.name} gently.')),
      );
    }
  }

  Future<void> _openPlantSeedDialog() async {
    final picked = await showDialog<PlantType>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Plant a New Seed', style: SeniorTextStyles.title(19)),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: PlantType.values.map((t) {
            return ActionChip(
              backgroundColor: SeniorColors.lightOrangeSurface,
              label: Text(
                t.name[0].toUpperCase() + t.name.substring(1),
                style: SeniorTextStyles.label(14, color: SeniorColors.deepOrange),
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
        SnackBar(content: Text('Planted ${picked.name}.')),
      );
    }
  }

  Future<void> _openAddDecorationDialog() async {
    final picked = await showDialog<DecorationType>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add Garden Decoration', style: SeniorTextStyles.title(19)),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: DecorationType.values.map((d) {
            return ActionChip(
              backgroundColor: SeniorColors.lightOrangeSurface,
              label: Text(
                d.name[0].toUpperCase() + d.name.substring(1),
                style: SeniorTextStyles.label(14, color: SeniorColors.deepOrange),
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
    await ref.read(gardenStateProvider.notifier).placeDecoration(picked, x, y);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added ${picked.name} to your garden.')),
      );
    }
  }

  Future<void> _removeSelectedDecoration() async {
    final dec = _selectedDecoration;
    if (dec == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${dec.name}?', style: SeniorTextStyles.title(19)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove',
                style: TextStyle(color: SeniorColors.deepOrange)),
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
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 98),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SeniorClayCard(
                    backgroundColor: SeniorColors.lightOrangeSurface,
                    borderColor: SeniorColors.secondaryBorder,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.yard_rounded,
                          size: 30,
                          color: SeniorColors.primaryOrange,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Digital Garden',
                                  style: SeniorTextStyles.title(19)),
                              Text(
                                'Level ${xp.levelInfo.level} • ${xp.totalXP} XP',
                                style: SeniorTextStyles.body(13.5),
                              ),
                            ],
                          ),
                        ),
                        SeniorIconButton(
                          icon: _isEditMode
                              ? Icons.check_rounded
                              : Icons.open_with_rounded,
                          tooltip: _isEditMode ? 'Done Moving' : 'Move Objects',
                          onTap: () =>
                              setState(() => _isEditMode = !_isEditMode),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: gardenAsync.when(
                      loading: () => const SeniorLoadingState(
                        message: 'Opening your peaceful garden...',
                      ),
                      error: (_, __) => const SeniorEmptyState(
                        icon: Icons.yard_rounded,
                        title: 'Garden Unavailable',
                        subtitle: 'Could not load your garden right now.',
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
                                    color: SeniorColors.secondaryBorder,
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
                                  return SeniorClayCard(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    borderRadius: 16,
                                    backgroundColor: sel
                                        ? SeniorColors.primaryOrange
                                        : SeniorColors.whiteCard,
                                    borderColor: sel
                                        ? SeniorColors.deepOrange
                                        : SeniorColors.border,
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
                                          style: SeniorTextStyles.title(
                                            13.5,
                                            color: sel
                                                ? Colors.white
                                                : SeniorColors.primaryText,
                                          ),
                                        ),
                                        Text(
                                          'Stage ${p.growthStage} • 💧${p.waterCount}',
                                          style: SeniorTextStyles.label(
                                            11.5,
                                            color: sel
                                                ? Colors.white
                                                : SeniorColors.primaryOrange,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          const SizedBox(height: 10),
                          SeniorClayCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: SeniorPrimaryButton(
                                    label: 'Water',
                                    icon: Icons.water_drop_rounded,
                                    onPressed: garden.plants.isEmpty
                                        ? null
                                        : _waterSelected,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SeniorPrimaryButton(
                                    label: 'Plant',
                                    icon: Icons.yard_rounded,
                                    outlined: true,
                                    onPressed: _openPlantSeedDialog,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SeniorPrimaryButton(
                                    label: _selectedDecoration != null
                                        ? 'Remove'
                                        : 'Decor',
                                    icon: _selectedDecoration != null
                                        ? Icons.delete_outline_rounded
                                        : Icons.auto_awesome_rounded,
                                    outlined: true,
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
