import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/garden_models.dart';
import 'garden_object_preview.dart';

class GardenControlsBar extends StatelessWidget {
  final GardenWeather currentWeather;
  final Function(GardenWeather) onSelectWeather;
  final Function(PlantType type, String variety)? onStartPlantSeed;
  final Function(DecorationType type)? onStartPlaceDecor;
  final Function(GardenCatalogEntry entry)? onStagePlacement;

  final GardenControlMode activeMode;
  final bool? openCatalogIsPlant;
  final VoidCallback? onTapPlantMode;
  final VoidCallback? onTapDecorateMode;
  final VoidCallback? onCloseCatalog;
  final VoidCallback? onTapEditAddPlant;
  final VoidCallback? onTapEditAddDecor;

  final bool isEditMode;
  final bool isMoveToolActive;
  final String? activePlacementType;
  final GardenPendingPlacement? pendingPlacement;
  final bool isPendingLocationValid;

  final GardenPlant? selectedPlant;
  final GardenDecoration? selectedDecoration;

  final VoidCallback onEnterEditMode;
  final VoidCallback onSaveEditMode;
  final VoidCallback onCancelEditMode;
  final VoidCallback? onConfirmPlacement;
  final VoidCallback? onCancelPlacement;
  final Function(double dx, double dy)? onNudgePendingPlacement;
  final VoidCallback? onClearSelection;

  final VoidCallback? onToggleMoveTool;
  final Function(double dx, double dy)? onNudgeSelected;
  final Function(double rotation)? onChangeRotation;
  final Function(double rotation)? onCommitRotation;
  final Function(double scale)? onChangeScale;
  final Function(double scale)? onCommitScale;
  final VoidCallback? onWaterSelectedPlant;
  final VoidCallback? onInspectSelected;
  final VoidCallback? onDeleteSelected;

  const GardenControlsBar({
    super.key,
    required this.currentWeather,
    required this.onSelectWeather,
    this.onStartPlantSeed,
    this.onStartPlaceDecor,
    this.onStagePlacement,
    this.activeMode = GardenControlMode.browse,
    this.openCatalogIsPlant,
    this.onTapPlantMode,
    this.onTapDecorateMode,
    this.onCloseCatalog,
    this.onTapEditAddPlant,
    this.onTapEditAddDecor,
    this.isEditMode = false,
    this.isMoveToolActive = false,
    this.activePlacementType,
    this.pendingPlacement,
    this.isPendingLocationValid = true,
    this.selectedPlant,
    this.selectedDecoration,
    required this.onEnterEditMode,
    required this.onSaveEditMode,
    required this.onCancelEditMode,
    this.onConfirmPlacement,
    this.onCancelPlacement,
    this.onNudgePendingPlacement,
    this.onClearSelection,
    this.onToggleMoveTool,
    this.onNudgeSelected,
    this.onChangeRotation,
    this.onCommitRotation,
    this.onChangeScale,
    this.onCommitScale,
    this.onWaterSelectedPlant,
    this.onInspectSelected,
    this.onDeleteSelected,
  });

  void _handleSelectCatalogEntry(GardenCatalogEntry entry) {
    if (onStagePlacement != null) {
      onStagePlacement!(entry);
      return;
    }
    if (entry.isPlant && entry.plantType != null) {
      onStartPlantSeed?.call(entry.plantType!, entry.variety);
    } else if (!entry.isPlant && entry.decorationType != null) {
      onStartPlaceDecor?.call(entry.decorationType!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasSelection = selectedPlant != null || selectedDecoration != null;
    final GardenCatalogEntry? stagedEntry = pendingPlacement?.entry ??
        (activePlacementType != null
            ? catalogEntryFromPlacementToken(activePlacementType!)
            : null);

    final bool isPlantPanelOpen =
        !isEditMode && activeMode == GardenControlMode.plant && openCatalogIsPlant == true;
    final bool isDecorPanelOpen =
        !isEditMode && activeMode == GardenControlMode.decorate && openCatalogIsPlant == false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Active Placement Confirmation Card
        if (stagedEntry != null) ...[
          _buildPlacementStagingBanner(isDark, stagedEntry),
          const SizedBox(height: 10),
        ],

        // Mode Switch Strip: Plant | Decorate | Edit
        if (!isEditMode) ...[
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onTapPlantMode,
                  icon: Icon(
                    isPlantPanelOpen
                        ? Icons.expand_less_rounded
                        : Icons.local_florist_rounded,
                    size: 17,
                  ),
                  label: const Text('Plant', overflow: TextOverflow.ellipsis),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isPlantPanelOpen
                        ? const Color(0xFF047857)
                        : const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    elevation: isPlantPanelOpen ? 3 : 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: isPlantPanelOpen
                        ? const BorderSide(color: Color(0xFFA7F3D0), width: 1.6)
                        : BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onTapDecorateMode,
                  icon: Icon(
                    isDecorPanelOpen
                        ? Icons.expand_less_rounded
                        : Icons.deck_rounded,
                    size: 17,
                  ),
                  label: const Text('Decorate', overflow: TextOverflow.ellipsis),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDecorPanelOpen
                        ? AppColors.primaryDark
                        : AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: isDecorPanelOpen ? 3 : 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: isDecorPanelOpen
                        ? const BorderSide(
                            color: AppColors.secondaryLight, width: 1.6)
                        : BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEnterEditMode,
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: const Text('Edit', overflow: TextOverflow.ellipsis),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark
                        ? AppColors.primaryLight
                        : AppColors.primaryDark,
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.55),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ] else ...[
          // Dedicated Select / Edit Mode Toolbar (Save Changes / Cancel Changes / Quick Add)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFFF59E0B).withOpacity(0.55),
                width: 1.4,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.design_services_rounded,
                            size: 18, color: Color(0xFFD97706)),
                        const SizedBox(width: 6),
                        Text(
                          'Garden Edit Mode',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : const Color(0xFF24243A),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          onPressed: onCancelEditMode,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isDark
                                ? AppColors.darkTextSecondary
                                : const Color(0xFF4B5563),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: onSaveEditMode,
                          icon: const Icon(Icons.check_rounded, size: 16),
                          label: const Text('Save'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onTapEditAddPlant,
                        icon: Icon(
                          openCatalogIsPlant == true
                              ? Icons.expand_less_rounded
                              : Icons.add_rounded,
                          size: 16,
                        ),
                        label: const Text('+ Plant / Tree'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: openCatalogIsPlant == true
                              ? const Color(0xFF10B981).withOpacity(0.14)
                              : null,
                          foregroundColor: const Color(0xFF059669),
                          side: const BorderSide(color: Color(0xFF10B981)),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onTapEditAddDecor,
                        icon: Icon(
                          openCatalogIsPlant == false
                              ? Icons.expand_less_rounded
                              : Icons.add_rounded,
                          size: 16,
                        ),
                        label: const Text('+ Decor'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: openCatalogIsPlant == false
                              ? AppColors.primary.withValues(alpha: 0.14)
                              : null,
                          foregroundColor: isDark
                              ? AppColors.primaryLight
                              : AppColors.primaryDark,
                          side: const BorderSide(color: AppColors.primary),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (!hasSelection &&
                    stagedEntry == null &&
                    openCatalogIsPlant == null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Tap any object in the 3D scene to identify, move, rotate, resize, or remove it.',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        // Mode-Filtered Inline Catalog Panel (Plant OR Decorate ONLY — never mixed, always closable)
        if (openCatalogIsPlant != null) ...[
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {}, // Consume taps inside card so outside-tap dismissal ignores card body
            child: _InlineGardenCatalogPanel(
              isDark: isDark,
              isPlantMode: openCatalogIsPlant!,
              onStageEntry: _handleSelectCatalogEntry,
              onClose: onCloseCatalog ?? () {},
            ),
          ),
        ],

        // Contextual Selected Object Manipulation Panel (Works in Browse AND Edit Mode!)
        if (hasSelection) ...[
          const SizedBox(height: 12),
          _buildSelectedObjectPanel(context, isDark),
        ],

        const SizedBox(height: 12),

        // Weather Selector Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildWeatherPill(
                isDark: isDark,
                weather: GardenWeather.sunny,
                label: 'Sunny',
                icon: '☀️',
                isActive: currentWeather == GardenWeather.sunny,
              ),
              const SizedBox(width: 8),
              _buildWeatherPill(
                isDark: isDark,
                weather: GardenWeather.cloudy,
                label: 'Cloudy',
                icon: '☁️',
                isActive: currentWeather == GardenWeather.cloudy,
              ),
              const SizedBox(width: 8),
              _buildWeatherPill(
                isDark: isDark,
                weather: GardenWeather.rainy,
                label: 'Rainy',
                icon: '🌧️',
                isActive: currentWeather == GardenWeather.rainy,
              ),
              const SizedBox(width: 8),
              _buildWeatherPill(
                isDark: isDark,
                weather: GardenWeather.evening,
                label: 'Evening',
                icon: '🌙',
                isActive: currentWeather == GardenWeather.evening,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlacementStagingBanner(
      bool isDark, GardenCatalogEntry entry) {
    final accent = Color(entry.accentColorValue);
    final validSpot = isPendingLocationValid;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: validSpot
              ? const Color(0xFF10B981)
              : const Color(0xFFF59E0B),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GardenObjectPreviewBadge.fromEntry(
                entry,
                size: 46,
                selected: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${entry.emoji} Placing ${entry.name}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : const Color(0xFF24243A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      validSpot
                          ? 'Tap open terrain or drag marker in 3D, then confirm Place.'
                          : '⚠️ That spot is in the pond — move onto green grass.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: validSpot
                            ? (isDark
                                ? AppColors.darkTextSecondary
                                : const Color(0xFF6B7280))
                            : const Color(0xFFD97706),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onNudgePendingPlacement != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Position:',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : const Color(0xFF6B7280),
                      ),
                    ),
                    _nudgeBtn(Icons.keyboard_arrow_left_rounded, 'Left',
                        () => onNudgePendingPlacement!(-5, 0)),
                    _nudgeBtn(Icons.keyboard_arrow_up_rounded, 'Up',
                        () => onNudgePendingPlacement!(0, -5)),
                    _nudgeBtn(Icons.keyboard_arrow_down_rounded, 'Down',
                        () => onNudgePendingPlacement!(0, 5)),
                    _nudgeBtn(Icons.keyboard_arrow_right_rounded, 'Right',
                        () => onNudgePendingPlacement!(5, 0)),
                  ],
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    onPressed: onCancelPlacement,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                  if (onConfirmPlacement != null) ...[
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: validSpot ? onConfirmPlacement : null,
                      icon: const Icon(Icons.check_circle_rounded, size: 16),
                      label: const Text('Place'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedObjectPanel(BuildContext context, bool isDark) {
    final bool isPlant = selectedPlant != null;
    final GardenObjectIdentity identity = isPlant
        ? identifyPlant(selectedPlant!)
        : identifyDecoration(selectedDecoration!);
    final Color accent = Color(identity.accentColorValue);

    final String subtitle = isPlant
        ? '${identity.category.emoji} ${identity.category.label} • Stage ${selectedPlant!.growthStage}${selectedPlant!.variety.isNotEmpty ? ' • ${selectedPlant!.variety}' : ''}'
        : '${identity.category.emoji} ${identity.category.label}';
    final double rotation =
        isPlant ? selectedPlant!.rotation : selectedDecoration!.rotation;
    final double scale =
        isPlant ? selectedPlant!.scale : selectedDecoration!.scale;

    final bool canWater = isPlant && selectedPlant!.canWater();
    final int waitMins = isPlant ? selectedPlant!.waitMinutesRemaining() : 0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accent.withOpacity(0.55),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GardenObjectPreviewBadge.fromIdentity(
                identity,
                size: 46,
                selected: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      identity.labeledName,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : const Color(0xFF24243A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onClearSelection,
                icon: const Icon(Icons.close_rounded, size: 15),
                label: const Text('Deselect', style: TextStyle(fontSize: 11.5)),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isPlant && !isEditMode)
                ElevatedButton.icon(
                  onPressed: canWater ? onWaterSelectedPlant : null,
                  icon: const Icon(Icons.water_drop_rounded, size: 15),
                  label: Text(
                    canWater ? 'Water (+10 XP)' : 'Hydrated (${waitMins}m)',
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF38BDF8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ChoiceChip(
                avatar: Icon(
                  Icons.open_with_rounded,
                  size: 15,
                  color: isMoveToolActive
                      ? Colors.white
                      : const Color(0xFF059669),
                ),
                label: Text(
                  isMoveToolActive ? 'Drag Active' : 'Move',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isMoveToolActive
                        ? Colors.white
                        : (isDark
                            ? AppColors.darkTextPrimary
                            : const Color(0xFF065F46)),
                  ),
                ),
                selected: isMoveToolActive,
                selectedColor: const Color(0xFF10B981),
                onSelected: (_) => onToggleMoveTool?.call(),
              ),
              OutlinedButton.icon(
                onPressed: onInspectSelected,
                icon: const Icon(Icons.info_outline_rounded, size: 15),
                label: const Text('Details', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onDeleteSelected,
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 15, color: AppColors.errorRed),
                label: const Text(
                  'Delete',
                  style: TextStyle(fontSize: 12, color: AppColors.errorRed),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: AppColors.errorRed.withOpacity(0.45)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),
          if (onNudgeSelected != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Hold & drag object in 3D view, or nudge:',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : const Color(0xFF6B7280),
                    ),
                  ),
                ),
                _nudgeBtn(Icons.keyboard_arrow_left_rounded, 'Move Left',
                    () => onNudgeSelected!(-5, 0)),
                _nudgeBtn(Icons.keyboard_arrow_up_rounded, 'Move Up',
                    () => onNudgeSelected!(0, -5)),
                _nudgeBtn(Icons.keyboard_arrow_down_rounded, 'Move Down',
                    () => onNudgeSelected!(0, 5)),
                _nudgeBtn(Icons.keyboard_arrow_right_rounded, 'Move Right',
                    () => onNudgeSelected!(5, 0)),
              ],
            ),

          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.rotate_right_rounded,
                  size: 15, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                'Rotate (${rotation.round()}°)',
                style:
                    const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
              Expanded(
                child: Slider(
                  value: rotation.clamp(0.0, 360.0),
                  min: 0,
                  max: 360,
                  divisions: 24,
                  activeColor: AppColors.primary,
                  onChanged: onChangeRotation,
                  onChangeEnd: onCommitRotation,
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.aspect_ratio_rounded,
                  size: 15, color: Color(0xFF10B981)),
              const SizedBox(width: 6),
              Text(
                'Resize (${scale.toStringAsFixed(2)}x)',
                style:
                    const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
              Expanded(
                child: Slider(
                  value: scale.clamp(0.65, 1.65),
                  min: 0.65,
                  max: 1.65,
                  divisions: 10,
                  activeColor: const Color(0xFF10B981),
                  onChanged: onChangeScale,
                  onChangeEnd: onCommitScale,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _nudgeBtn(IconData icon, String tooltip, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Tooltip(
        message: tooltip,
        child: Container(
          margin: const EdgeInsets.only(left: 4),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 17, color: AppColors.primary),
        ),
      ),
    );
  }

  Widget _buildWeatherPill({
    required bool isDark,
    required GardenWeather weather,
    required String label,
    required String icon,
    required bool isActive,
  }) {
    return InkWell(
      onTap: () => onSelectWeather(weather),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primary.withValues(alpha: 0.16)
              : (isDark ? AppColors.darkCard : AppColors.card),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive
                ? AppColors.primary
                : (isDark ? AppColors.darkDivider : AppColors.divider),
            width: isActive ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: isActive
                    ? (isDark ? AppColors.primaryLight : AppColors.primaryDark)
                    : (isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineGardenCatalogPanel extends StatefulWidget {
  final bool isDark;
  final bool isPlantMode;
  final ValueChanged<GardenCatalogEntry> onStageEntry;
  final VoidCallback onClose;

  const _InlineGardenCatalogPanel({
    required this.isDark,
    required this.isPlantMode,
    required this.onStageEntry,
    required this.onClose,
  });

  @override
  State<_InlineGardenCatalogPanel> createState() =>
      _InlineGardenCatalogPanelState();
}

class _InlineGardenCatalogPanelState extends State<_InlineGardenCatalogPanel> {
  GardenObjectCategory? _activeCategory;
  GardenCatalogEntry? _selectedEntry;

  @override
  void initState() {
    super.initState();
    _syncDefaultSelection();
  }

  @override
  void didUpdateWidget(covariant _InlineGardenCatalogPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlantMode != widget.isPlantMode) {
      _activeCategory = null;
      _syncDefaultSelection();
    }
  }

  void _syncDefaultSelection() {
    final items = _filteredEntries;
    _selectedEntry = items.isNotEmpty ? items.first : null;
  }

  List<GardenObjectCategory> get _allowedCategories =>
      widget.isPlantMode ? plantModeCategories : decorateModeCategories;

  List<GardenCatalogEntry> get _filteredEntries {
    final modeItems = catalogEntriesForMode(isPlantMode: widget.isPlantMode);
    if (_activeCategory == null) return modeItems;
    return modeItems.where((e) => e.category == _activeCategory).toList();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _filteredEntries;
    final width = MediaQuery.of(context).size.width;
    final int crossAxisCount = width < 330 ? 1 : (width >= 640 ? 3 : 2);
    final Color modeAccent =
        widget.isPlantMode ? const Color(0xFF10B981) : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: widget.isDark ? AppColors.darkCard : AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: modeAccent.withOpacity(0.55),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: modeAccent.withOpacity(0.10),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                widget.isPlantMode ? '🌱' : '🏡',
                style: const TextStyle(fontSize: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isPlantMode
                          ? 'Plant Catalog'
                          : 'Decorate Catalog',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: widget.isDark
                            ? AppColors.darkTextPrimary
                            : const Color(0xFF24243A),
                      ),
                    ),
                    Text(
                      widget.isPlantMode
                          ? 'Only plantable trees, flowers & botanicals'
                          : 'Only lanterns, seating, stones, fountains & structures',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: widget.isDark
                            ? AppColors.darkTextSecondary
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: widget.onClose,
                icon: const Icon(Icons.close_rounded, size: 17),
                label: const Text('Close', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  foregroundColor: widget.isDark
                      ? AppColors.darkTextSecondary
                      : const Color(0xFF4B5563),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  minimumSize: Size.zero,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Mode-specific Category Tabs only
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildCategoryTab(
                  label: widget.isPlantMode ? '🌱 All Plants' : '🏡 All Decor',
                  active: _activeCategory == null,
                  accent: modeAccent,
                  onTap: () {
                    setState(() {
                      _activeCategory = null;
                      final list = _filteredEntries;
                      _selectedEntry = list.isNotEmpty ? list.first : null;
                    });
                  },
                ),
                const SizedBox(width: 8),
                ..._allowedCategories.map((cat) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildCategoryTab(
                      label: cat.tabLabel,
                      active: _activeCategory == cat,
                      accent: Color(cat.accentColorValue),
                      onTap: () {
                        setState(() {
                          _activeCategory = cat;
                          final list = _filteredEntries;
                          if (list.isNotEmpty &&
                              (_selectedEntry == null ||
                                  _selectedEntry!.category != cat)) {
                            _selectedEntry = list.first;
                          }
                        });
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),

          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: GridView.builder(
              shrinkWrap: true,
              itemCount: entries.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: crossAxisCount == 1 ? 114 : 144,
              ),
              itemBuilder: (context, index) {
                final entry = entries[index];
                final isSelected = _selectedEntry?.key == entry.key;
                final accent = Color(entry.accentColorValue);

                return InkWell(
                  onTap: () => setState(() => _selectedEntry = entry),
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? accent.withOpacity(0.11)
                          : (widget.isDark
                              ? AppColors.darkSurface
                              : AppColors.surface),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? accent
                            : (widget.isDark
                                ? AppColors.darkDivider
                                : const Color(0xFFE5E7EB)),
                        width: isSelected ? 1.8 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            GardenObjectPreviewBadge.fromEntry(
                              entry,
                              size: 42,
                              selected: isSelected,
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: () => widget.onStageEntry(entry),
                              borderRadius: BorderRadius.circular(9),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 5),
                                decoration: BoxDecoration(
                                  color: accent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.add_rounded,
                                        size: 13, color: Colors.white),
                                    SizedBox(width: 2),
                                    Text(
                                      'Add',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${entry.emoji} ${entry.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: widget.isDark
                                ? AppColors.darkTextPrimary
                                : const Color(0xFF24243A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Expanded(
                          child: Text(
                            entry.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              height: 1.25,
                              color: widget.isDark
                                  ? AppColors.darkTextSecondary
                                  : const Color(0xFF6B7280),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          if (_selectedEntry != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: widget.isDark
                    ? AppColors.darkSurface
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color:
                      Color(_selectedEntry!.accentColorValue).withOpacity(0.4),
                ),
              ),
              child: Row(
                children: [
                  GardenObjectPreviewBadge.fromEntry(
                    _selectedEntry!,
                    size: 38,
                    selected: true,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_selectedEntry!.emoji} ${_selectedEntry!.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: widget.isDark
                                ? AppColors.darkTextPrimary
                                : const Color(0xFF24243A),
                          ),
                        ),
                        Text(
                          _selectedEntry!.category.tabLabel,
                          style: TextStyle(
                            fontSize: 11,
                            color: widget.isDark
                                ? AppColors.darkTextSecondary
                                : const Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => widget.onStageEntry(_selectedEntry!),
                    icon: const Icon(Icons.place_rounded, size: 15),
                    label: const Text('Add Selected'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          Color(_selectedEntry!.accentColorValue),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryTab({
    required String label,
    required bool active,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? accent.withOpacity(0.18)
              : (widget.isDark
                  ? AppColors.darkSurface
                  : const Color(0xFFF3F4F6)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active
                ? accent
                : (widget.isDark
                    ? AppColors.darkDivider
                    : const Color(0xFFE5E7EB)),
            width: active ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.bold : FontWeight.w500,
            color: active
                ? (widget.isDark ? Colors.white : accent)
                : (widget.isDark
                    ? AppColors.darkTextPrimary
                    : const Color(0xFF4B5563)),
          ),
        ),
      ),
    );
  }
}
