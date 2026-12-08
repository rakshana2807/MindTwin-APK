import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/garden_models.dart';
import 'garden_object_preview.dart';

class GardenLegendEntry {
  final String groupKey;
  final bool isPlant;
  final GardenObjectIdentity identity;
  final List<String> itemIds;
  final List<Offset> positions;

  const GardenLegendEntry({
    required this.groupKey,
    required this.isPlant,
    required this.identity,
    required this.itemIds,
    required this.positions,
  });

  int get count => itemIds.length;
}

List<GardenLegendEntry> buildGardenLegendEntries(DigitalGardenState state) {
  final grouped = <String, _MutableLegendGroup>{};

  for (final p in state.plants) {
    final identity = identifyPlant(p);
    final key = 'plant:${p.type.name}:${identity.displayName.toLowerCase()}';
    final g = grouped.putIfAbsent(
      key,
      () => _MutableLegendGroup(
        groupKey: key,
        isPlant: true,
        identity: identity,
      ),
    );
    g.ids.add(p.id);
    g.positions.add(Offset(p.x, p.y));
  }

  for (final d in state.decorations) {
    final identity = identifyDecoration(d);
    final key = 'decor:${d.type.name}:${identity.displayName.toLowerCase()}';
    final g = grouped.putIfAbsent(
      key,
      () => _MutableLegendGroup(
        groupKey: key,
        isPlant: false,
        identity: identity,
      ),
    );
    g.ids.add(d.id);
    g.positions.add(Offset(d.x, d.y));
  }

  return grouped.values
      .map(
        (g) => GardenLegendEntry(
          groupKey: g.groupKey,
          isPlant: g.isPlant,
          identity: g.identity,
          itemIds: g.ids,
          positions: g.positions,
        ),
      )
      .toList();
}

class _MutableLegendGroup {
  final String groupKey;
  final bool isPlant;
  final GardenObjectIdentity identity;
  final List<String> ids = [];
  final List<Offset> positions = [];

  _MutableLegendGroup({
    required this.groupKey,
    required this.isPlant,
    required this.identity,
  });
}

/// Optional collapsible/selectable Garden Object Legend showing placed objects
/// grouped by species/type with counts (e.g. 🏮 Stone Lantern × 2).
class GardenInventoryLegend extends StatelessWidget {
  final DigitalGardenState gardenState;
  final String? selectedObjectId;
  final void Function({
    required bool isPlant,
    required String id,
    required Offset positionPercent,
  }) onSelectLegendItem;
  final VoidCallback onClose;

  const GardenInventoryLegend({
    super.key,
    required this.gardenState,
    required this.selectedObjectId,
    required this.onSelectLegendItem,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final entries = buildGardenLegendEntries(gardenState);
    final totalCount =
        gardenState.plants.length + gardenState.decorations.length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.32),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🗺️', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Garden Object Legend ($totalCount)',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : const Color(0xFF24243A),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onClose,
                icon: const Icon(Icons.expand_less_rounded, size: 17),
                label: const Text('Hide', style: TextStyle(fontSize: 11.5)),
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Tap any entry below to select & focus it in your 3D garden:',
            style: TextStyle(
              fontSize: 11.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No objects placed yet. Tap Plant or Decorate to begin!',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : const Color(0xFF6B7280),
                ),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: entries.map((entry) {
                final selectedIdx = selectedObjectId == null
                    ? -1
                    : entry.itemIds.indexOf(selectedObjectId!);
                final isSelected = selectedIdx != -1;
                final accent = Color(entry.identity.accentColorValue);

                return InkWell(
                  onTap: () {
                    final nextIdx = isSelected
                        ? (selectedIdx + 1) % entry.count
                        : 0;
                    onSelectLegendItem(
                      isPlant: entry.isPlant,
                      id: entry.itemIds[nextIdx],
                      positionPercent: entry.positions[nextIdx],
                    );
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? accent.withOpacity(0.14)
                          : (isDark
                              ? AppColors.darkSurface
                              : AppColors.surface),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? accent
                            : (isDark
                                ? AppColors.darkDivider
                                : const Color(0xFFE5E7EB)),
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GardenObjectPreviewBadge.fromIdentity(
                          entry.identity,
                          size: 28,
                          selected: isSelected,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            '${entry.identity.displayName} × ${entry.count}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : const Color(0xFF24243A),
                            ),
                          ),
                        ),
                        if (isSelected) ...[
                          const SizedBox(width: 5),
                          Icon(Icons.center_focus_strong_rounded,
                              size: 14, color: accent),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
