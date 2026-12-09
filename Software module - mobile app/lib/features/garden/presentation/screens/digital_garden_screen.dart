import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../domain/garden_models.dart';
import '../../../../providers/app_providers.dart';
import '../widgets/garden_3d_renderer.dart';
import '../widgets/garden_3d_scene_widget.dart';
import '../widgets/garden_controls_bar.dart';
import '../widgets/garden_challenges_card.dart';
import '../widgets/garden_inventory_legend.dart';
import '../widgets/garden_story_timeline.dart';
import '../widgets/plant_details_modal.dart';

export '../../../../providers/app_providers.dart' show gardenStateProvider, GardenNotifier;

class DigitalGardenScreen extends ConsumerStatefulWidget {
  const DigitalGardenScreen({super.key});

  @override
  ConsumerState<DigitalGardenScreen> createState() => _DigitalGardenScreenState();
}

class _DigitalGardenScreenState extends ConsumerState<DigitalGardenScreen> {
  GardenPlant? _selectedPlant;
  GardenDecoration? _selectedDecoration;
  String? _activePlacementType;
  String? _wateringPlantId;

  GardenControlMode _controlMode = GardenControlMode.browse;
  bool? _editCatalogIsPlant;
  bool _isMoveToolActive = false;
  bool _isInteractingWithViewport = false;
  bool _showLegend = false;
  bool _showObjectBadges = false;
  bool _isCommittingPlacement = false;

  bool get _isEditMode => _controlMode == GardenControlMode.edit;

  bool? get _openCatalogIsPlant {
    if (_controlMode == GardenControlMode.plant) return true;
    if (_controlMode == GardenControlMode.decorate) return false;
    if (_controlMode == GardenControlMode.edit) return _editCatalogIsPlant;
    return null;
  }

  bool get _isCatalogOpen => _openCatalogIsPlant != null;

  GardenPendingPlacement? _pendingPlacement;
  Offset? _focusTargetPercent;
  int _focusRequestTick = 0;

  // Draft lists in Edit Mode OR transient live preview during drag/slider adjustments
  List<GardenPlant>? _draftPlants;
  List<GardenDecoration>? _draftDecorations;
  GardenPlant? _liveTransformedPlant;
  GardenDecoration? _liveTransformedDecor;

  void _showToast(String message, {IconData icon = Icons.spa_rounded}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _enterEditMode(DigitalGardenState current,
      {GardenPlant? selectPlant, GardenDecoration? selectDecor}) {
    setState(() {
      _controlMode = GardenControlMode.edit;
      _editCatalogIsPlant = null;
      _isMoveToolActive = true;
      _draftPlants = List<GardenPlant>.from(current.plants);
      _draftDecorations = List<GardenDecoration>.from(current.decorations);
      _selectedPlant = selectPlant;
      _selectedDecoration = selectDecor;
      _liveTransformedPlant = null;
      _liveTransformedDecor = null;
      _pendingPlacement = null;
      _activePlacementType = null;
    });
  }

  void _cancelEditMode() {
    setState(() {
      _controlMode = GardenControlMode.browse;
      _editCatalogIsPlant = null;
      _isMoveToolActive = false;
      _draftPlants = null;
      _draftDecorations = null;
      _liveTransformedPlant = null;
      _liveTransformedDecor = null;
      _selectedPlant = null;
      _selectedDecoration = null;
      _pendingPlacement = null;
      _activePlacementType = null;
    });
    _showToast('Discarded unsaved layout changes.', icon: Icons.undo_rounded);
  }

  Future<void> _saveEditMode() async {
    if (_draftPlants == null || _draftDecorations == null) return;
    await ref.read(gardenStateProvider.notifier).commitEditedLayout(
          plants: _draftPlants!,
          decorations: _draftDecorations!,
        );
    if (!mounted) return;
    setState(() {
      _controlMode = GardenControlMode.browse;
      _editCatalogIsPlant = null;
      _isMoveToolActive = false;
      _draftPlants = null;
      _draftDecorations = null;
      _liveTransformedPlant = null;
      _liveTransformedDecor = null;
      _selectedPlant = null;
      _selectedDecoration = null;
      _pendingPlacement = null;
      _activePlacementType = null;
    });
    _showToast('Sanctuary 3D layout saved!', icon: Icons.check_circle_rounded);
  }

  void _togglePlantMode() {
    setState(() {
      _pendingPlacement = null;
      _activePlacementType = null;
      _selectedPlant = null;
      _selectedDecoration = null;
      _liveTransformedPlant = null;
      _liveTransformedDecor = null;
      _isMoveToolActive = false;
      _editCatalogIsPlant = null;
      _controlMode = _controlMode == GardenControlMode.plant
          ? GardenControlMode.browse
          : GardenControlMode.plant;
    });
  }

  void _toggleDecorateMode() {
    setState(() {
      _pendingPlacement = null;
      _activePlacementType = null;
      _selectedPlant = null;
      _selectedDecoration = null;
      _liveTransformedPlant = null;
      _liveTransformedDecor = null;
      _isMoveToolActive = false;
      _editCatalogIsPlant = null;
      _controlMode = _controlMode == GardenControlMode.decorate
          ? GardenControlMode.browse
          : GardenControlMode.decorate;
    });
  }

  void _toggleEditSubCatalog(bool isPlant) {
    if (_controlMode != GardenControlMode.edit) return;
    setState(() {
      _pendingPlacement = null;
      _activePlacementType = null;
      _editCatalogIsPlant = _editCatalogIsPlant == isPlant ? null : isPlant;
    });
  }

  void _closeCatalog() {
    setState(() {
      if (_controlMode == GardenControlMode.plant ||
          _controlMode == GardenControlMode.decorate) {
        _controlMode = GardenControlMode.browse;
      }
      _editCatalogIsPlant = null;
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedPlant = null;
      _selectedDecoration = null;
      _liveTransformedPlant = null;
      _liveTransformedDecor = null;
      _isMoveToolActive = false;
    });
  }

  void _stageCatalogEntry(GardenCatalogEntry entry) {
    final dryDefault = GardenTerrainMath.clampPlantPosition(44.0, 56.0);
    setState(() {
      if (_controlMode != GardenControlMode.edit) {
        _controlMode = GardenControlMode.browse;
      }
      _editCatalogIsPlant = null;
      _selectedPlant = null;
      _selectedDecoration = null;
      _liveTransformedPlant = null;
      _liveTransformedDecor = null;
      _isMoveToolActive = false;
      _activePlacementType = null;
      _pendingPlacement = GardenPendingPlacement(
        entry: entry,
        x: dryDefault.dx,
        y: dryDefault.dy,
      );
      _focusTargetPercent = dryDefault;
      _focusRequestTick++;
    });
    _showToast(
      '${entry.emoji} Previewing ${entry.name} — tap garden to position, then Place.',
    );
  }

  void _updatePendingPlacement(double x, double y) {
    if (_pendingPlacement == null) return;
    setState(() {
      _pendingPlacement = _pendingPlacement!.copyWith(
        x: x.clamp(8.0, 92.0),
        y: y.clamp(12.0, 88.0),
      );
    });
  }

  void _nudgePendingPlacement(double dx, double dy) {
    if (_pendingPlacement == null) return;
    _updatePendingPlacement(
      _pendingPlacement!.x + dx,
      _pendingPlacement!.y + dy,
    );
  }

  bool get _isPendingSpotValid {
    if (_pendingPlacement == null) return true;
    if (!_pendingPlacement!.entry.isPlant) return true;
    return !GardenTerrainMath.isInsidePondPercent(
      _pendingPlacement!.x,
      _pendingPlacement!.y,
    );
  }

  Future<void> _confirmPendingPlacement() async {
    final pending = _pendingPlacement;
    if (pending == null || _isCommittingPlacement) return;
    if (!_isPendingSpotValid) {
      _showToast(
        'That spot is in the pond — move onto the green meadow!',
        icon: Icons.water_drop_rounded,
      );
      return;
    }

    _isCommittingPlacement = true;
    final entry = pending.entry;
    final px = pending.x.clamp(8.0, 92.0);
    final py = pending.y.clamp(12.0, 88.0);

    try {
      if (_isEditMode && _draftPlants != null && _draftDecorations != null) {
        if (entry.isPlant && entry.plantType != null) {
          final created = GardenPlant(
            id: 'plant-${DateTime.now().microsecondsSinceEpoch}',
            type: entry.plantType!,
            name: entry.name,
            variety: entry.variety,
            x: px,
            y: py,
            growthStage: 1,
            stageProgress: 0.0,
            waterCount: 0,
            plantedAt: DateTime.now(),
          );
          setState(() {
            _draftPlants!.add(created);
            _pendingPlacement = null;
            _activePlacementType = null;
            _selectedPlant = created;
            _selectedDecoration = null;
          });
          _showToast('${entry.emoji} ${created.name} planted! Save when done.',
              icon: Icons.local_florist_rounded);
        } else if (!entry.isPlant && entry.decorationType != null) {
          final created = GardenDecoration(
            id: 'decor-${DateTime.now().microsecondsSinceEpoch}',
            type: entry.decorationType!,
            name: entry.name,
            x: px,
            y: py,
            placedAt: DateTime.now(),
          );
          setState(() {
            _draftDecorations!.add(created);
            _pendingPlacement = null;
            _activePlacementType = null;
            _selectedDecoration = created;
            _selectedPlant = null;
          });
          _showToast('${entry.emoji} ${created.name} placed! Save when done.',
              icon: Icons.deck_rounded);
        }
        return;
      }

      // Clear pending placement first so double-taps cannot create duplicates
      setState(() {
        _pendingPlacement = null;
        _activePlacementType = null;
      });

      if (entry.isPlant && entry.plantType != null) {
        await ref.read(gardenStateProvider.notifier).plantSeed(
              entry.plantType!,
              px,
              py,
              variety: entry.variety.isNotEmpty ? entry.variety : entry.name,
            );
        if (!mounted) return;
        final updatedPlants = ref.read(gardenStateProvider).value?.plants;
        setState(() {
          if (updatedPlants != null && updatedPlants.isNotEmpty) {
            _selectedPlant = updatedPlants.last;
            _selectedDecoration = null;
          }
        });
        _showToast(
          '${entry.emoji} ${entry.name} planted! (+15 XP)',
          icon: Icons.local_florist_rounded,
        );
      } else if (!entry.isPlant && entry.decorationType != null) {
        await ref.read(gardenStateProvider.notifier).placeDecoration(
              entry.decorationType!,
              px,
              py,
            );
        if (!mounted) return;
        final updatedDecors =
            ref.read(gardenStateProvider).value?.decorations;
        setState(() {
          if (updatedDecors != null && updatedDecors.isNotEmpty) {
            _selectedDecoration = updatedDecors.last;
            _selectedPlant = null;
          }
        });
        _showToast(
          '${entry.emoji} ${entry.name} placed! (+10 XP)',
          icon: Icons.deck_rounded,
        );
      }
    } finally {
      _isCommittingPlacement = false;
    }
  }

  void _cancelPendingPlacement() {
    setState(() {
      _pendingPlacement = null;
      _activePlacementType = null;
    });
  }

  void _selectFromLegend(
    DigitalGardenState activeState, {
    required bool isPlant,
    required String id,
    required Offset positionPercent,
  }) {
    setState(() {
      if (_controlMode == GardenControlMode.plant ||
          _controlMode == GardenControlMode.decorate) {
        _controlMode = GardenControlMode.browse;
      }
      _editCatalogIsPlant = null;
      _pendingPlacement = null;
      _activePlacementType = null;
      if (isPlant) {
        final match = activeState.plants.where((p) => p.id == id).toList();
        _selectedPlant = match.isNotEmpty ? match.first : null;
        _selectedDecoration = null;
      } else {
        final match = activeState.decorations.where((d) => d.id == id).toList();
        _selectedDecoration = match.isNotEmpty ? match.first : null;
        _selectedPlant = null;
      }
      _focusTargetPercent = positionPercent;
      _focusRequestTick++;
    });
  }

  void _handlePlaceObject(double x, double y) {
    if (_activePlacementType == null) return;

    if (_activePlacementType!.startsWith('plant:')) {
      if (GardenTerrainMath.isInsidePondPercent(x, y)) {
        _showToast(
          'That spot is in the pond — tap the green meadow around it!',
          icon: Icons.water_drop_rounded,
        );
        return;
      }

      final payload = _activePlacementType!.substring(6);
      final parts = payload.split('|');
      final type = PlantType.values.firstWhere((t) => t.name == parts.first);
      final variety = parts.length > 1 ? parts[1] : '';

      if (_isEditMode && _draftPlants != null) {
        final item = plantCatalog.firstWhere(
          (p) => p.type == type,
          orElse: () => plantCatalog.first,
        );
        final created = GardenPlant(
          id: 'plant-${DateTime.now().microsecondsSinceEpoch}',
          type: type,
          name: variety.isNotEmpty ? variety : item.name,
          variety: variety,
          x: x.clamp(8.0, 92.0),
          y: y.clamp(12.0, 88.0),
          growthStage: 1,
          stageProgress: 0.0,
          waterCount: 0,
          plantedAt: DateTime.now(),
        );
        setState(() {
          _draftPlants!.add(created);
          _selectedPlant = created;
          _selectedDecoration = null;
          _activePlacementType = null;
        });
        _showToast('${created.name} planted! Drag or Save when done.',
            icon: Icons.local_florist_rounded);
      } else {
        ref.read(gardenStateProvider.notifier).plantSeed(
              type,
              x,
              y,
              variety: variety,
            );
        setState(() => _activePlacementType = null);
        _showToast(
          '${variety.isNotEmpty ? variety : 'Seed'} planted in 3D sanctuary! (+15 XP)',
          icon: Icons.local_florist_rounded,
        );
      }
      return;
    }

    if (_activePlacementType!.startsWith('decor:')) {
      final typeStr = _activePlacementType!.substring(6);
      final type = DecorationType.values.firstWhere((t) => t.name == typeStr);

      if (_isEditMode && _draftDecorations != null) {
        final item = decorationCatalog.firstWhere(
          (d) => d.type == type,
          orElse: () => decorationCatalog.first,
        );
        final created = GardenDecoration(
          id: 'decor-${DateTime.now().microsecondsSinceEpoch}',
          type: type,
          name: item.name,
          x: x.clamp(8.0, 92.0),
          y: y.clamp(12.0, 88.0),
          placedAt: DateTime.now(),
        );
        setState(() {
          _draftDecorations!.add(created);
          _selectedDecoration = created;
          _selectedPlant = null;
          _activePlacementType = null;
        });
        _showToast('${created.name} placed! Drag, rotate or tap Save.',
            icon: Icons.deck_rounded);
      } else {
        ref.read(gardenStateProvider.notifier).placeDecoration(type, x, y);
        setState(() => _activePlacementType = null);
        _showToast('Decoration arranged in 3D sanctuary! (+10 XP)',
            icon: Icons.deck_rounded);
      }
    }
  }

  void _handleMoveObject(
      DigitalGardenState savedState, String kind, String id, double x, double y) {
    if (kind == 'plant') {
      final constrained = GardenTerrainMath.clampPlantPosition(x, y);
      if (_isEditMode && _draftPlants != null) {
        final idx = _draftPlants!.indexWhere((p) => p.id == id);
        if (idx != -1) {
          final updated = _draftPlants![idx].copyWith(
            x: constrained.dx,
            y: constrained.dy,
          );
          setState(() {
            _draftPlants![idx] = updated;
            _selectedPlant = updated;
            _selectedDecoration = null;
          });
        }
      } else {
        final existing =
            savedState.plants.where((p) => p.id == id).toList();
        if (existing.isNotEmpty) {
          final updated = existing.first.copyWith(
            x: constrained.dx,
            y: constrained.dy,
          );
          setState(() {
            _liveTransformedPlant = updated;
            _selectedPlant = updated;
            _selectedDecoration = null;
          });
        }
      }
    } else if (kind == 'decor') {
      final nx = x.clamp(8.0, 92.0);
      final ny = y.clamp(12.0, 88.0);
      if (_isEditMode && _draftDecorations != null) {
        final idx = _draftDecorations!.indexWhere((d) => d.id == id);
        if (idx != -1) {
          final updated = _draftDecorations![idx].copyWith(x: nx, y: ny);
          setState(() {
            _draftDecorations![idx] = updated;
            _selectedDecoration = updated;
            _selectedPlant = null;
          });
        }
      } else {
        final existing =
            savedState.decorations.where((d) => d.id == id).toList();
        if (existing.isNotEmpty) {
          final updated = existing.first.copyWith(x: nx, y: ny);
          setState(() {
            _liveTransformedDecor = updated;
            _selectedDecoration = updated;
            _selectedPlant = null;
          });
        }
      }
    }
  }

  Future<void> _handleMoveEnd(String kind, String id) async {
    if (_isEditMode) return;
    if (kind == 'plant' && _liveTransformedPlant?.id == id) {
      final moved = _liveTransformedPlant!;
      await ref.read(gardenStateProvider.notifier).updatePlantTransform(
            id,
            x: moved.x,
            y: moved.y,
          );
      if (!mounted) return;
      setState(() {
        _liveTransformedPlant = null;
        _selectedPlant = moved;
      });
    } else if (kind == 'decor' && _liveTransformedDecor?.id == id) {
      final moved = _liveTransformedDecor!;
      await ref.read(gardenStateProvider.notifier).updateDecorationTransform(
            id,
            x: moved.x,
            y: moved.y,
          );
      if (!mounted) return;
      setState(() {
        _liveTransformedDecor = null;
        _selectedDecoration = moved;
      });
    }
  }

  Future<void> _nudgeSelected(
      DigitalGardenState currentState, double dx, double dy) async {
    if (_selectedPlant != null) {
      final rawX = (_selectedPlant!.x + dx).clamp(8.0, 92.0);
      final rawY = (_selectedPlant!.y + dy).clamp(12.0, 88.0);
      final clamped = GardenTerrainMath.clampPlantPosition(rawX, rawY);
      if (_isEditMode && _draftPlants != null) {
        final idx = _draftPlants!.indexWhere((p) => p.id == _selectedPlant!.id);
        if (idx != -1) {
          final updated = _draftPlants![idx].copyWith(
            x: clamped.dx,
            y: clamped.dy,
          );
          setState(() {
            _draftPlants![idx] = updated;
            _selectedPlant = updated;
          });
        }
      } else {
        final updated = _selectedPlant!.copyWith(
          x: clamped.dx,
          y: clamped.dy,
        );
        setState(() => _selectedPlant = updated);
        await ref.read(gardenStateProvider.notifier).updatePlantTransform(
              updated.id,
              x: updated.x,
              y: updated.y,
            );
      }
    } else if (_selectedDecoration != null) {
      final nx = (_selectedDecoration!.x + dx).clamp(8.0, 92.0);
      final ny = (_selectedDecoration!.y + dy).clamp(12.0, 88.0);
      if (_isEditMode && _draftDecorations != null) {
        final idx = _draftDecorations!
            .indexWhere((d) => d.id == _selectedDecoration!.id);
        if (idx != -1) {
          final updated = _draftDecorations![idx].copyWith(x: nx, y: ny);
          setState(() {
            _draftDecorations![idx] = updated;
            _selectedDecoration = updated;
          });
        }
      } else {
        final updated = _selectedDecoration!.copyWith(x: nx, y: ny);
        setState(() => _selectedDecoration = updated);
        await ref.read(gardenStateProvider.notifier).updateDecorationTransform(
              updated.id,
              x: updated.x,
              y: updated.y,
            );
      }
    }
  }

  void _updateSelectedRotation(double deg) {
    if (_selectedPlant != null) {
      if (_isEditMode && _draftPlants != null) {
        final idx = _draftPlants!.indexWhere((p) => p.id == _selectedPlant!.id);
        if (idx != -1) {
          final updated = _draftPlants![idx].copyWith(rotation: deg);
          setState(() {
            _draftPlants![idx] = updated;
            _selectedPlant = updated;
          });
        }
      } else {
        final updated = _selectedPlant!.copyWith(rotation: deg);
        setState(() {
          _liveTransformedPlant = updated;
          _selectedPlant = updated;
        });
      }
    } else if (_selectedDecoration != null) {
      if (_isEditMode && _draftDecorations != null) {
        final idx = _draftDecorations!
            .indexWhere((d) => d.id == _selectedDecoration!.id);
        if (idx != -1) {
          final updated = _draftDecorations![idx].copyWith(rotation: deg);
          setState(() {
            _draftDecorations![idx] = updated;
            _selectedDecoration = updated;
          });
        }
      } else {
        final updated = _selectedDecoration!.copyWith(rotation: deg);
        setState(() {
          _liveTransformedDecor = updated;
          _selectedDecoration = updated;
        });
      }
    }
  }

  Future<void> _commitRotation(double deg) async {
    if (_isEditMode) return;
    if (_selectedPlant != null) {
      final id = _selectedPlant!.id;
      await ref
          .read(gardenStateProvider.notifier)
          .updatePlantTransform(id, rotation: deg);
      if (mounted) setState(() => _liveTransformedPlant = null);
    } else if (_selectedDecoration != null) {
      final id = _selectedDecoration!.id;
      await ref
          .read(gardenStateProvider.notifier)
          .updateDecorationTransform(id, rotation: deg);
      if (mounted) setState(() => _liveTransformedDecor = null);
    }
  }

  void _updateSelectedScale(double nextScale) {
    if (_selectedPlant != null) {
      if (_isEditMode && _draftPlants != null) {
        final idx = _draftPlants!.indexWhere((p) => p.id == _selectedPlant!.id);
        if (idx != -1) {
          final updated = _draftPlants![idx].copyWith(scale: nextScale);
          setState(() {
            _draftPlants![idx] = updated;
            _selectedPlant = updated;
          });
        }
      } else {
        final updated = _selectedPlant!.copyWith(scale: nextScale);
        setState(() {
          _liveTransformedPlant = updated;
          _selectedPlant = updated;
        });
      }
    } else if (_selectedDecoration != null) {
      if (_isEditMode && _draftDecorations != null) {
        final idx = _draftDecorations!
            .indexWhere((d) => d.id == _selectedDecoration!.id);
        if (idx != -1) {
          final updated = _draftDecorations![idx].copyWith(scale: nextScale);
          setState(() {
            _draftDecorations![idx] = updated;
            _selectedDecoration = updated;
          });
        }
      } else {
        final updated = _selectedDecoration!.copyWith(scale: nextScale);
        setState(() {
          _liveTransformedDecor = updated;
          _selectedDecoration = updated;
        });
      }
    }
  }

  Future<void> _commitScale(double nextScale) async {
    if (_isEditMode) return;
    if (_selectedPlant != null) {
      final id = _selectedPlant!.id;
      await ref
          .read(gardenStateProvider.notifier)
          .updatePlantTransform(id, scale: nextScale);
      if (mounted) setState(() => _liveTransformedPlant = null);
    } else if (_selectedDecoration != null) {
      final id = _selectedDecoration!.id;
      await ref
          .read(gardenStateProvider.notifier)
          .updateDecorationTransform(id, scale: nextScale);
      if (mounted) setState(() => _liveTransformedDecor = null);
    }
  }

  Future<void> _confirmAndDeleteSelected() async {
    final targetPlant = _selectedPlant;
    final targetDecor = _selectedDecoration;
    if (targetPlant == null && targetDecor == null) return;

    final itemName = targetPlant?.name ?? targetDecor!.name;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Object?'),
        content: Text(
          'Remove "$itemName" from your 3D Digital Garden? This change will be saved permanently.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    if (targetPlant != null) {
      _draftPlants?.removeWhere((p) => p.id == targetPlant.id);
      await ref.read(gardenStateProvider.notifier).removePlant(targetPlant.id);
      if (!mounted) return;
      _clearSelection();
      _showToast('Removed ${targetPlant.name} permanently.',
          icon: Icons.delete_outline_rounded);
    } else if (targetDecor != null) {
      _draftDecorations?.removeWhere((d) => d.id == targetDecor.id);
      await ref
          .read(gardenStateProvider.notifier)
          .removeDecoration(targetDecor.id);
      if (!mounted) return;
      _clearSelection();
      _showToast('Removed ${targetDecor.name} permanently.',
          icon: Icons.delete_outline_rounded);
    }
  }

  void _handleWaterPlant(String plantId) {
    final currentGarden = ref.read(gardenStateProvider).value;
    final matching =
        currentGarden?.plants.where((p) => p.id == plantId).toList() ?? [];
    if (matching.isNotEmpty && !matching.first.canWater()) {
      final mins = matching.first.waitMinutesRemaining();
      _showToast('Plant already hydrated! Next watering in ${mins}m.',
          icon: Icons.water_drop_outlined);
      return;
    }

    setState(() => _wateringPlantId = plantId);
    ref.read(gardenStateProvider.notifier).waterPlant(plantId);
    _showToast('Watered plant! Care progress updated (+10 XP)',
        icon: Icons.water_drop_rounded);

    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _wateringPlantId = null);
    });
  }

  void _openPlantDetailsSheet(
      GardenPlant plant, DigitalGardenState savedState) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) {
        return PlantDetailsModal(
          plant: plant,
          onWater: _handleWaterPlant,
          onDismiss: () => Navigator.pop(modalCtx),
          onEditInGarden: () => _enterEditMode(savedState, selectPlant: plant),
        );
      },
    );
  }

  void _openDecorationDetailsSheet(
      GardenDecoration decor, DigitalGardenState savedState) {
    final item = decorationCatalog.firstWhere(
      (d) => d.type == decor.type,
      orElse: () => decorationCatalog.first,
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) {
        return Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(item.symbol, style: const TextStyle(fontSize: 34)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          decor.name,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : const Color(0xFF24243A),
                          ),
                        ),
                        Text(
                          'Rotation ${decor.rotation.round()}° • Scale ${decor.scale.toStringAsFixed(2)}x',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : const Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(modalCtx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                item.description,
                style: TextStyle(
                  fontSize: 13.5,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : const Color(0xFF4B5563),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(modalCtx);
                    _enterEditMode(savedState, selectDecor: decor);
                  },
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Edit Placement in 3D'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  DigitalGardenState _buildActiveRenderState(DigitalGardenState savedState) {
    if (_isEditMode && _draftPlants != null && _draftDecorations != null) {
      return savedState.copyWith(
        plants: _draftPlants,
        decorations: _draftDecorations,
      );
    }

    List<GardenPlant> plants = savedState.plants;
    if (_liveTransformedPlant != null) {
      plants = plants
          .map((p) =>
              p.id == _liveTransformedPlant!.id ? _liveTransformedPlant! : p)
          .toList();
    }

    List<GardenDecoration> decors = savedState.decorations;
    if (_liveTransformedDecor != null) {
      decors = decors
          .map((d) =>
              d.id == _liveTransformedDecor!.id ? _liveTransformedDecor! : d)
          .toList();
    }

    return savedState.copyWith(plants: plants, decorations: decors);
  }

  @override
  Widget build(BuildContext context) {
    final gardenAsync = ref.watch(gardenStateProvider);
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;

    final bool hasBlockingUiOverlay = _isCatalogOpen ||
        _pendingPlacement != null ||
        _activePlacementType != null ||
        _showLegend ||
        _isEditMode ||
        _selectedPlant != null ||
        _selectedDecoration != null;

    return PopScope(
      canPop: !hasBlockingUiOverlay,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isCatalogOpen) {
          _closeCatalog();
          return;
        }
        if (_pendingPlacement != null || _activePlacementType != null) {
          _cancelPendingPlacement();
          return;
        }
        if (_showLegend) {
          setState(() => _showLegend = false);
          return;
        }
        if (_isEditMode) {
          _cancelEditMode();
          return;
        }
        if (_selectedPlant != null || _selectedDecoration != null) {
          _clearSelection();
        }
      },
      child: Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        title: Text(
          '3D Digital Garden',
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: p.textPrimary,
            fontSize: 20,
          ),
        ),
        backgroundColor: p.canvasMid.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (gardenAsync.hasValue)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                onPressed: () => setState(() => _showLegend = !_showLegend),
                icon: const Text('🗺️', style: TextStyle(fontSize: 15)),
                label: Text(
                  _showLegend ? 'Hide Legend' : 'Legend',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark ? AppColors.primaryLight : AppColors.primaryDark,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: _showLegend
                      ? AppColors.primary.withValues(alpha: 0.16)
                      : Colors.transparent,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          if (!_isEditMode && gardenAsync.hasValue)
            IconButton(
              icon: Icon(Icons.refresh_rounded, color: p.accentBlue),
              onPressed: () =>
                  ref.read(gardenStateProvider.notifier).loadGarden(),
              tooltip: 'Sync Garden',
            ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: gardenAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: p.accentBlue),
        ),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 48, color: Color(0xFFF87171)),
              const SizedBox(height: 12),
              Text('Failed to load garden: $err'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () =>
                    ref.read(gardenStateProvider.notifier).loadGarden(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (savedState) {
          final activeState = _buildActiveRenderState(savedState);

          // Keep _selectedPlant / _selectedDecoration synchronized with live updates
          GardenPlant? effectiveSelectedPlant;
          if (_selectedPlant != null) {
            final match = activeState.plants
                .where((p) => p.id == _selectedPlant!.id)
                .toList();
            effectiveSelectedPlant = match.isNotEmpty ? match.first : null;
          }
          GardenDecoration? effectiveSelectedDecor;
          if (_selectedDecoration != null) {
            final match = activeState.decorations
                .where((d) => d.id == _selectedDecoration!.id)
                .toList();
            effectiveSelectedDecor = match.isNotEmpty ? match.first : null;
          }

          final challenges = [
            GardenChallenge(
              id: 'ch-water',
              title: 'Mindful Hydration',
              description: 'Water any plant in your sanctuary today.',
              targetCount: 1,
              currentCount: savedState.totalWaterCount > 0 ? 1 : 0,
              rewardXP: 10,
              completed: savedState.claimedChallengeIds.contains('ch-water'),
              type: 'water',
            ),
            GardenChallenge(
              id: 'ch-plant',
              title: 'Sanctuary Nursery',
              description: 'Plant a new flower, lavender, tree or succulent.',
              targetCount: 1,
              currentCount: savedState.plants.length > 3 ? 1 : 0,
              rewardXP: 15,
              completed: savedState.claimedChallengeIds.contains('ch-plant'),
              type: 'plant',
            ),
            GardenChallenge(
              id: 'ch-decor',
              title: 'Garden Architecture',
              description: 'Place or arrange a stone, lantern, bush, or bench.',
              targetCount: 1,
              currentCount: savedState.decorations.length > 2 ? 1 : 0,
              rewardXP: 10,
              completed: savedState.claimedChallengeIds.contains('ch-decor'),
              type: 'decorate',
            ),
            GardenChallenge(
              id: 'ch-visit',
              title: 'Quiet Presence',
              description: 'Rest in the 3D garden and enjoy the atmosphere.',
              targetCount: 1,
              currentCount: 1,
              rewardXP: 10,
              completed: savedState.claimedChallengeIds.contains('ch-visit'),
              type: 'visit',
            ),
          ];

          final xpSummary = ref.watch(userXpProvider);
          final wellnessPoints = xpSummary.totalXP;
          final richnessLevel = wellnessPoints >= 250
              ? 4
              : wellnessPoints >= 140
                  ? 3
                  : wellnessPoints >= 60
                      ? 2
                      : 1;

          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              if (_isCatalogOpen) {
                _closeCatalog();
              }
            },
            child: SingleChildScrollView(
              physics: _isInteractingWithViewport
                  ? const NeverScrollableScrollPhysics()
                  : const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                // Top Sanctuary Stats Row
                Row(
                  children: [
                    _buildStatPill(
                      icon: Icons.local_florist_rounded,
                      value: '${activeState.plants.length}',
                      label: 'Plants',
                      color: const Color(0xFF10B981),
                    ),
                    const SizedBox(width: 8),
                    _buildStatPill(
                      icon: Icons.water_drop_rounded,
                      value: '${savedState.totalWaterCount}',
                      label: 'Waters',
                      color: const Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 8),
                    _buildStatPill(
                      icon: Icons.auto_awesome_rounded,
                      value: '${xpSummary.totalXP}',
                      label: 'XP',
                      color: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Interactive 3D Sanctuary Viewport
                Garden3DSceneWidget(
                  gardenState: activeState,
                  selectedPlant: effectiveSelectedPlant,
                  selectedDecoration: effectiveSelectedDecor,
                  activePlacementType: _activePlacementType,
                  pendingPlacement: _pendingPlacement,
                  onUpdatePendingPlacement: _updatePendingPlacement,
                  focusTargetPercent: _focusTargetPercent,
                  focusRequestTick: _focusRequestTick,
                  showObjectBadges: _showObjectBadges,
                  onToggleObjectBadges: () =>
                      setState(() => _showObjectBadges = !_showObjectBadges),
                  wateringPlantId: _wateringPlantId,
                  richnessLevel: richnessLevel,
                  isEditMode: _isEditMode,
                  isMoveToolActive: _isMoveToolActive,
                  onViewportTouchChanged: (locked) {
                    if (_isInteractingWithViewport != locked && mounted) {
                      setState(() => _isInteractingWithViewport = locked);
                    }
                  },
                  onSelectPlant: (p) {
                    setState(() {
                      if (_controlMode == GardenControlMode.plant ||
                          _controlMode == GardenControlMode.decorate) {
                        _controlMode = GardenControlMode.browse;
                      }
                      _editCatalogIsPlant = null;
                      _selectedPlant = p;
                      _selectedDecoration = null;
                    });
                  },
                  onSelectDecoration: (d) {
                    setState(() {
                      if (_controlMode == GardenControlMode.plant ||
                          _controlMode == GardenControlMode.decorate) {
                        _controlMode = GardenControlMode.browse;
                      }
                      _editCatalogIsPlant = null;
                      _selectedDecoration = d;
                      _selectedPlant = null;
                    });
                  },
                  onPlaceObject: _handlePlaceObject,
                  onMoveObject: (kind, id, x, y) =>
                      _handleMoveObject(savedState, kind, id, x, y),
                  onMoveEnd: _handleMoveEnd,
                  onClearSelection: _clearSelection,
                  onBackgroundTap: () {
                    if (_isCatalogOpen) {
                      _closeCatalog();
                    }
                  },
                ),
                const SizedBox(height: 14),

                if (_showLegend) ...[
                  GardenInventoryLegend(
                    gardenState: activeState,
                    selectedObjectId:
                        effectiveSelectedPlant?.id ?? effectiveSelectedDecor?.id,
                    onSelectLegendItem: ({
                      required isPlant,
                      required id,
                      required positionPercent,
                    }) =>
                        _selectFromLegend(
                      activeState,
                      isPlant: isPlant,
                      id: id,
                      positionPercent: positionPercent,
                    ),
                    onClose: () => setState(() => _showLegend = false),
                  ),
                  const SizedBox(height: 12),
                ],

                // Contextual Object Actions, Plant/Decorate/Edit Controls & Weather
                GardenControlsBar(
                  currentWeather: savedState.weather,
                  onSelectWeather: (w) =>
                      ref.read(gardenStateProvider.notifier).setWeather(w),
                  activeMode: _controlMode,
                  openCatalogIsPlant: _openCatalogIsPlant,
                  onTapPlantMode: _togglePlantMode,
                  onTapDecorateMode: _toggleDecorateMode,
                  onCloseCatalog: _closeCatalog,
                  onTapEditAddPlant: () => _toggleEditSubCatalog(true),
                  onTapEditAddDecor: () => _toggleEditSubCatalog(false),
                  onStagePlacement: _stageCatalogEntry,
                  onStartPlantSeed: (type, variety) {
                    final entry = catalogEntryForPlant(type, variety);
                    if (entry != null) {
                      _stageCatalogEntry(entry);
                    }
                  },
                  onStartPlaceDecor: (type) {
                    _stageCatalogEntry(catalogEntryForDecoration(type));
                  },
                  isEditMode: _isEditMode,
                  isMoveToolActive: _isMoveToolActive,
                  activePlacementType: _activePlacementType,
                  pendingPlacement: _pendingPlacement,
                  isPendingLocationValid: _isPendingSpotValid,
                  selectedPlant: effectiveSelectedPlant,
                  selectedDecoration: effectiveSelectedDecor,
                  onEnterEditMode: () => _enterEditMode(
                    savedState,
                    selectPlant: effectiveSelectedPlant,
                    selectDecor: effectiveSelectedDecor,
                  ),
                  onSaveEditMode: _saveEditMode,
                  onCancelEditMode: _cancelEditMode,
                  onConfirmPlacement: _confirmPendingPlacement,
                  onCancelPlacement: _cancelPendingPlacement,
                  onNudgePendingPlacement: _nudgePendingPlacement,
                  onClearSelection: _clearSelection,
                  onToggleMoveTool: () =>
                      setState(() => _isMoveToolActive = !_isMoveToolActive),
                  onNudgeSelected: (dx, dy) =>
                      _nudgeSelected(savedState, dx, dy),
                  onChangeRotation: _updateSelectedRotation,
                  onCommitRotation: _commitRotation,
                  onChangeScale: _updateSelectedScale,
                  onCommitScale: _commitScale,
                  onWaterSelectedPlant: effectiveSelectedPlant != null
                      ? () => _handleWaterPlant(effectiveSelectedPlant!.id)
                      : null,
                  onInspectSelected: () {
                    if (effectiveSelectedPlant != null) {
                      _openPlantDetailsSheet(effectiveSelectedPlant, savedState);
                    } else if (effectiveSelectedDecor != null) {
                      _openDecorationDetailsSheet(
                          effectiveSelectedDecor, savedState);
                    }
                  },
                  onDeleteSelected: _confirmAndDeleteSelected,
                ),
                const SizedBox(height: 14),

                _buildWellbeingIndicator(activeState),
                const SizedBox(height: 16),

                GardenChallengesCard(
                  challenges: challenges,
                  onClaim: (id, xp) {
                    ref.read(gardenStateProvider.notifier).claimChallenge(id, xp);
                    _showToast('Claimed +$xp XP!',
                        icon: Icons.celebration_rounded);
                  },
                ),
                const SizedBox(height: 16),

                GardenStoryTimeline(stories: savedState.weeklyStories),
                const SizedBox(height: 36),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
      ),
    ),
  );
}

  Widget _buildStatPill({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    return Expanded(
      child: IcyNeumorphicCard(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        borderRadius: 16,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                '$value $label',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: p.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWellbeingIndicator(DigitalGardenState activeState) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final snapshot =
        GardenWellbeingCalculator.fromScore(activeState.wellbeingScore);
    final accent = snapshot.accentColor;

    return IcyNeumorphicCard(
      key: const Key('garden_wellbeing_indicator'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(snapshot.icon, color: accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        snapshot.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                    Text(
                      snapshot.supportiveMessage,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  snapshot.subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: p.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
