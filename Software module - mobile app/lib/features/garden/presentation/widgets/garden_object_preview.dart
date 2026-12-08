import 'package:flutter/material.dart';
import '../../domain/garden_models.dart';

/// Compact stylized thumbnail badge combining a miniature category backdrop,
/// soft depth shadow, and recognizable object emoji for clear visual identity.
class GardenObjectPreviewBadge extends StatelessWidget {
  final String emoji;
  final Color accentColor;
  final GardenObjectCategory category;
  final double size;
  final bool selected;

  const GardenObjectPreviewBadge({
    super.key,
    required this.emoji,
    required this.accentColor,
    required this.category,
    this.size = 52,
    this.selected = false,
  });

  factory GardenObjectPreviewBadge.fromEntry(
    GardenCatalogEntry entry, {
    double size = 52,
    bool selected = false,
  }) {
    return GardenObjectPreviewBadge(
      emoji: entry.emoji,
      accentColor: Color(entry.accentColorValue),
      category: entry.category,
      size: size,
      selected: selected,
    );
  }

  factory GardenObjectPreviewBadge.fromIdentity(
    GardenObjectIdentity identity, {
    double size = 48,
    bool selected = false,
  }) {
    return GardenObjectPreviewBadge(
      emoji: identity.emoji,
      accentColor: Color(identity.accentColorValue),
      category: identity.category,
      size: size,
      selected: selected,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWater = category == GardenObjectCategory.water;
    final isLight = category == GardenObjectCategory.lighting;
    final Color topTint = isWater
        ? const Color(0xFFE0F2FE)
        : isLight
            ? const Color(0xFFFEF3C7)
            : accentColor.withOpacity(0.14);
    final Color bottomTint = isWater
        ? const Color(0xFFBAE6FD)
        : isLight
            ? const Color(0xFFFDE68A).withOpacity(0.65)
            : const Color(0xFFDCFCE7).withOpacity(0.8);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topTint, bottomTint],
        ),
        border: Border.all(
          color: selected
              ? accentColor
              : accentColor.withOpacity(0.32),
          width: selected ? 2.0 : 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(selected ? 0.24 : 0.08),
            blurRadius: selected ? 10 : 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft 3D pedestal shadow beneath the object
          Positioned(
            bottom: size * 0.14,
            child: Container(
              width: size * 0.56,
              height: size * 0.16,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.11),
                borderRadius: BorderRadius.circular(size),
              ),
            ),
          ),
          // Crisp centerpiece object emoji
          Text(
            emoji,
            style: TextStyle(fontSize: size * 0.50),
          ),
          // Tiny category indicator dot/badge in top-right corner
          Positioned(
            top: 3,
            right: 4,
            child: Text(
              category.emoji,
              style: TextStyle(fontSize: size * 0.22),
            ),
          ),
        ],
      ),
    );
  }
}
