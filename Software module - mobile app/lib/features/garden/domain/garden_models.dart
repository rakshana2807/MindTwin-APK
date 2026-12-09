import 'dart:math';
import 'garden_wellbeing.dart';

export 'garden_wellbeing.dart';

enum PlantType {
  flower,
  lavender,
  sunflower,
  tree,
  succulent,
}

enum DecorationType {
  stone,
  bench,
  lantern,
  fountain,
  windchime,
  birdbath,
  shrub,
  archway,
}

enum GardenWeather {
  sunny,
  cloudy,
  rainy,
  evening,
}

class PlantCatalogItem {
  final PlantType type;
  final String name;
  final String description;
  final String icon;
  final String colorHex;
  final String bloomEmoji;
  final String bloomName;

  const PlantCatalogItem({
    required this.type,
    required this.name,
    required this.description,
    required this.icon,
    required this.colorHex,
    required this.bloomEmoji,
    required this.bloomName,
  });
}

class DecorationCatalogItem {
  final DecorationType type;
  final String name;
  final String description;
  final String icon;
  final String symbol;

  const DecorationCatalogItem({
    required this.type,
    required this.name,
    required this.description,
    required this.icon,
    required this.symbol,
  });
}

const List<PlantCatalogItem> plantCatalog = [
  PlantCatalogItem(
    type: PlantType.lavender,
    name: 'Lavender Plant',
    description: 'Soothing purple stalks with aromatic gentle blossoms.',
    icon: 'local_florist',
    colorHex: '#7C3AED',
    bloomEmoji: '🪻',
    bloomName: 'Fragrant Lavender',
  ),
  PlantCatalogItem(
    type: PlantType.flower,
    name: 'Pastel Cosmos',
    description: 'Delicate pink and violet petals that sway in the gentle breeze.',
    icon: 'filter_vintage',
    colorHex: '#DB2777',
    bloomEmoji: '🌸',
    bloomName: 'Pink Cosmos',
  ),
  PlantCatalogItem(
    type: PlantType.sunflower,
    name: 'Golden Sunflower',
    description: 'Bright golden petals that gently face the warm sunlight.',
    icon: 'wb_sunny',
    colorHex: '#D97706',
    bloomEmoji: '🌻',
    bloomName: 'Golden Bloom',
  ),
  PlantCatalogItem(
    type: PlantType.tree,
    name: 'Blossom Tree',
    description: 'A small, sturdy bonsai tree with gentle budding branches.',
    icon: 'park',
    colorHex: '#059669',
    bloomEmoji: '🌳',
    bloomName: 'Flowering Cherry',
  ),
  PlantCatalogItem(
    type: PlantType.succulent,
    name: 'Jade Succulent',
    description: 'A cute rosette succulent that thrives with patient care.',
    icon: 'spa',
    colorHex: '#0D9488',
    bloomEmoji: '🪴',
    bloomName: 'Rosette Jade',
  ),
];

const List<DecorationCatalogItem> decorationCatalog = [
  DecorationCatalogItem(
    type: DecorationType.lantern,
    name: 'Stone Lantern',
    description: 'Warm amber lantern that casts cozy glows during twilight.',
    icon: 'lightbulb',
    symbol: '🏮',
  ),
  DecorationCatalogItem(
    type: DecorationType.bench,
    name: 'Garden Bench',
    description: 'A peaceful wooden rest spot under the garden canopy.',
    icon: 'chair',
    symbol: '🪑',
  ),
  DecorationCatalogItem(
    type: DecorationType.birdbath,
    name: 'Stone Birdbath',
    description: 'A smooth stone basin inviting gentle songbirds to visit.',
    icon: 'water_drop',
    symbol: '🕊️',
  ),
  DecorationCatalogItem(
    type: DecorationType.stone,
    name: 'Zen River Stones',
    description: 'Smooth stacked stones fostering stillness and balance.',
    icon: 'landscape',
    symbol: '🪨',
  ),
  DecorationCatalogItem(
    type: DecorationType.fountain,
    name: 'Lotus Fountain',
    description: 'A gentle bubbling fountain with soft rippling water.',
    icon: 'water',
    symbol: '⛲',
  ),
  DecorationCatalogItem(
    type: DecorationType.windchime,
    name: 'Bamboo Windchime',
    description: 'Melodic bamboo tubes that sway softly with each breeze.',
    icon: 'music_note',
    symbol: '🎐',
  ),
  DecorationCatalogItem(
    type: DecorationType.shrub,
    name: 'Flowering Hydrangea Bush',
    description: 'Lush rounded garden shrub with soft pastel blossoms.',
    icon: 'eco',
    symbol: '🌿',
  ),
  DecorationCatalogItem(
    type: DecorationType.archway,
    name: 'Cedar Garden Archway',
    description: 'Warm timber trellis wrapped in climbing sanctuary vines.',
    icon: 'park',
    symbol: '⛩️',
  ),
];

const Map<PlantType, List<String>> plantVarieties = {
  PlantType.lavender: ['French Lavender', 'Silver Mist Lavender', 'Wild Meadow Lavender'],
  PlantType.flower: ['Pastel Cosmos', 'White Daisy', 'Soft Peony'],
  PlantType.sunflower: ['Golden Sunflower', 'Sunburst Marigold', 'Amber Zinnia'],
  PlantType.tree: ['Cherry Blossom', 'Japanese Maple', 'Whispering Cypress'],
  PlantType.succulent: ['Rosette Jade', 'Moonlight Echeveria', 'Emerald Lotus'],
};

enum GardenControlMode {
  browse,
  plant,
  decorate,
  edit,
}

enum GardenObjectCategory {
  trees,
  flowers,
  plants,
  lighting,
  decor,
  water,
}

const List<GardenObjectCategory> plantModeCategories = [
  GardenObjectCategory.trees,
  GardenObjectCategory.flowers,
  GardenObjectCategory.plants,
];

const List<GardenObjectCategory> decorateModeCategories = [
  GardenObjectCategory.lighting,
  GardenObjectCategory.decor,
  GardenObjectCategory.water,
];

extension GardenObjectCategoryMeta on GardenObjectCategory {
  String get label {
    switch (this) {
      case GardenObjectCategory.trees:
        return 'Trees';
      case GardenObjectCategory.flowers:
        return 'Flowers';
      case GardenObjectCategory.plants:
        return 'Plants';
      case GardenObjectCategory.lighting:
        return 'Lighting';
      case GardenObjectCategory.decor:
        return 'Decor';
      case GardenObjectCategory.water:
        return 'Water';
    }
  }

  String get emoji {
    switch (this) {
      case GardenObjectCategory.trees:
        return '🌳';
      case GardenObjectCategory.flowers:
        return '🌸';
      case GardenObjectCategory.plants:
        return '🪴';
      case GardenObjectCategory.lighting:
        return '💡';
      case GardenObjectCategory.decor:
        return '🪨';
      case GardenObjectCategory.water:
        return '💧';
    }
  }

  String get tabLabel => '$emoji $label';

  int get accentColorValue {
    switch (this) {
      case GardenObjectCategory.trees:
        return 0xFF059669;
      case GardenObjectCategory.flowers:
        return 0xFFDB2777;
      case GardenObjectCategory.plants:
        return 0xFF0D9488;
      case GardenObjectCategory.lighting:
        return 0xFFD97706;
      case GardenObjectCategory.decor:
        return 0xFF6366F1;
      case GardenObjectCategory.water:
        return 0xFF0284C7;
    }
  }
}

class GardenCatalogEntry {
  final String key;
  final bool isPlant;
  final PlantType? plantType;
  final String variety;
  final DecorationType? decorationType;
  final GardenObjectCategory category;
  final String name;
  final String subtitle;
  final String emoji;
  final int accentColorValue;

  const GardenCatalogEntry({
    required this.key,
    required this.isPlant,
    this.plantType,
    this.variety = '',
    this.decorationType,
    required this.category,
    required this.name,
    required this.subtitle,
    required this.emoji,
    required this.accentColorValue,
  });

  String get placementToken =>
      isPlant ? 'plant:${plantType!.name}|$variety' : 'decor:${decorationType!.name}';
}

class GardenObjectIdentity {
  final String emoji;
  final String displayName;
  final GardenObjectCategory category;
  final int accentColorValue;

  const GardenObjectIdentity({
    required this.emoji,
    required this.displayName,
    required this.category,
    required this.accentColorValue,
  });

  String get labeledName => '$emoji $displayName';
}

class GardenPendingPlacement {
  final GardenCatalogEntry entry;
  final double x;
  final double y;

  const GardenPendingPlacement({
    required this.entry,
    required this.x,
    required this.y,
  });

  GardenPendingPlacement copyWith({
    GardenCatalogEntry? entry,
    double? x,
    double? y,
  }) {
    return GardenPendingPlacement(
      entry: entry ?? this.entry,
      x: x ?? this.x,
      y: y ?? this.y,
    );
  }
}

const List<GardenCatalogEntry> gardenPlaceableCatalog = [
  // Trees
  GardenCatalogEntry(
    key: 'plant:tree|Cherry Blossom',
    isPlant: true,
    plantType: PlantType.tree,
    variety: 'Cherry Blossom',
    category: GardenObjectCategory.trees,
    name: 'Cherry Blossom',
    subtitle: 'Blush pink blossoms over sculpted warm bark',
    emoji: '🌸',
    accentColorValue: 0xFFEC4899,
  ),
  GardenCatalogEntry(
    key: 'plant:tree|Japanese Maple',
    isPlant: true,
    plantType: PlantType.tree,
    variety: 'Japanese Maple',
    category: GardenObjectCategory.trees,
    name: 'Japanese Maple',
    subtitle: 'Crimson & amber canopy with forked branches',
    emoji: '🍁',
    accentColorValue: 0xFFEA580C,
  ),
  GardenCatalogEntry(
    key: 'plant:tree|Whispering Cypress',
    isPlant: true,
    plantType: PlantType.tree,
    variety: 'Whispering Cypress',
    category: GardenObjectCategory.trees,
    name: 'Whispering Cypress',
    subtitle: 'Layered evergreen pine tiers standing tall',
    emoji: '🌲',
    accentColorValue: 0xFF15803D,
  ),

  // Flowers
  GardenCatalogEntry(
    key: 'plant:lavender|French Lavender',
    isPlant: true,
    plantType: PlantType.lavender,
    variety: 'French Lavender',
    category: GardenObjectCategory.flowers,
    name: 'French Lavender',
    subtitle: 'Aromatic violet spikes above sage leaves',
    emoji: '🪻',
    accentColorValue: 0xFF7C3AED,
  ),
  GardenCatalogEntry(
    key: 'plant:lavender|Silver Mist Lavender',
    isPlant: true,
    plantType: PlantType.lavender,
    variety: 'Silver Mist Lavender',
    category: GardenObjectCategory.flowers,
    name: 'Silver Mist Lavender',
    subtitle: 'Soft pastel lilac whorls in silver foliage',
    emoji: '💜',
    accentColorValue: 0xFF8B5CF6,
  ),
  GardenCatalogEntry(
    key: 'plant:lavender|Wild Meadow Lavender',
    isPlant: true,
    plantType: PlantType.lavender,
    variety: 'Wild Meadow Lavender',
    category: GardenObjectCategory.flowers,
    name: 'Wild Meadow Lavender',
    subtitle: 'Breezy meadow stems with deep plum tips',
    emoji: '🌾',
    accentColorValue: 0xFF6D28D9,
  ),
  GardenCatalogEntry(
    key: 'plant:flower|Pastel Cosmos',
    isPlant: true,
    plantType: PlantType.flower,
    variety: 'Pastel Cosmos',
    category: GardenObjectCategory.flowers,
    name: 'Pastel Cosmos',
    subtitle: 'Soft cupped pink petals on swaying stems',
    emoji: '🌷',
    accentColorValue: 0xFFDB2777,
  ),
  GardenCatalogEntry(
    key: 'plant:flower|White Daisy',
    isPlant: true,
    plantType: PlantType.flower,
    variety: 'White Daisy',
    category: GardenObjectCategory.flowers,
    name: 'White Daisy',
    subtitle: 'Crisp sunlit white blooms with golden centers',
    emoji: '🌼',
    accentColorValue: 0xFFEAB308,
  ),
  GardenCatalogEntry(
    key: 'plant:flower|Soft Peony',
    isPlant: true,
    plantType: PlantType.flower,
    variety: 'Soft Peony',
    category: GardenObjectCategory.flowers,
    name: 'Soft Peony',
    subtitle: 'Full rose-pink layered petals in bloom',
    emoji: '🌺',
    accentColorValue: 0xFFF43F5E,
  ),
  GardenCatalogEntry(
    key: 'plant:sunflower|Golden Sunflower',
    isPlant: true,
    plantType: PlantType.sunflower,
    variety: 'Golden Sunflower',
    category: GardenObjectCategory.flowers,
    name: 'Golden Sunflower',
    subtitle: 'Tall golden ray petals turning toward sunlight',
    emoji: '🌻',
    accentColorValue: 0xFFD97706,
  ),
  GardenCatalogEntry(
    key: 'plant:sunflower|Sunburst Marigold',
    isPlant: true,
    plantType: PlantType.sunflower,
    variety: 'Sunburst Marigold',
    category: GardenObjectCategory.flowers,
    name: 'Sunburst Marigold',
    subtitle: 'Warm tangerine blossoms atop broad green leaves',
    emoji: '🏵️',
    accentColorValue: 0xFFEA580C,
  ),
  GardenCatalogEntry(
    key: 'plant:sunflower|Amber Zinnia',
    isPlant: true,
    plantType: PlantType.sunflower,
    variety: 'Amber Zinnia',
    category: GardenObjectCategory.flowers,
    name: 'Amber Zinnia',
    subtitle: 'Vibrant rose-coral bloom standing proudly',
    emoji: '🌹',
    accentColorValue: 0xFFE11D48,
  ),

  // Plants & Shrubs
  GardenCatalogEntry(
    key: 'plant:succulent|Rosette Jade',
    isPlant: true,
    plantType: PlantType.succulent,
    variety: 'Rosette Jade',
    category: GardenObjectCategory.plants,
    name: 'Rosette Jade',
    subtitle: 'Plump emerald rosette leaves with calm symmetry',
    emoji: '🪴',
    accentColorValue: 0xFF0D9488,
  ),
  GardenCatalogEntry(
    key: 'plant:succulent|Moonlight Echeveria',
    isPlant: true,
    plantType: PlantType.succulent,
    variety: 'Moonlight Echeveria',
    category: GardenObjectCategory.plants,
    name: 'Moonlight Echeveria',
    subtitle: 'Cool seafoam-mint succulent cluster',
    emoji: '🪷',
    accentColorValue: 0xFF14B8A6,
  ),
  GardenCatalogEntry(
    key: 'plant:succulent|Emerald Lotus',
    isPlant: true,
    plantType: PlantType.succulent,
    variety: 'Emerald Lotus',
    category: GardenObjectCategory.plants,
    name: 'Emerald Lotus',
    subtitle: 'Compact spring-green rosette sprout',
    emoji: '🌱',
    accentColorValue: 0xFF10B981,
  ),
  // Decorative Garden Shrubs & Structures
  GardenCatalogEntry(
    key: 'decor:shrub',
    isPlant: false,
    decorationType: DecorationType.shrub,
    category: GardenObjectCategory.decor,
    name: 'Flowering Hydrangea Bush',
    subtitle: 'Decorative rounded bush dotted with soft sky blooms',
    emoji: '🌿',
    accentColorValue: 0xFF16A34A,
  ),

  // Lighting
  GardenCatalogEntry(
    key: 'decor:lantern',
    isPlant: false,
    decorationType: DecorationType.lantern,
    category: GardenObjectCategory.lighting,
    name: 'Stone Lantern',
    subtitle: 'Warm glowing granite toro lantern for dusk calm',
    emoji: '🏮',
    accentColorValue: 0xFFF59E0B,
  ),

  // Decorations
  GardenCatalogEntry(
    key: 'decor:bench',
    isPlant: false,
    decorationType: DecorationType.bench,
    category: GardenObjectCategory.decor,
    name: 'Garden Bench',
    subtitle: 'Slatted cedar seat with wrought iron frame',
    emoji: '🪑',
    accentColorValue: 0xFFB45309,
  ),
  GardenCatalogEntry(
    key: 'decor:stone',
    isPlant: false,
    decorationType: DecorationType.stone,
    category: GardenObjectCategory.decor,
    name: 'Zen River Stones',
    subtitle: 'Balanced stacked stones on raked gravel base',
    emoji: '🪨',
    accentColorValue: 0xFF64748B,
  ),
  GardenCatalogEntry(
    key: 'decor:windchime',
    isPlant: false,
    decorationType: DecorationType.windchime,
    category: GardenObjectCategory.decor,
    name: 'Bamboo Windchime',
    subtitle: 'Swaying golden bamboo tubes on cedar stand',
    emoji: '🎐',
    accentColorValue: 0xFFCA8A04,
  ),
  GardenCatalogEntry(
    key: 'decor:archway',
    isPlant: false,
    decorationType: DecorationType.archway,
    category: GardenObjectCategory.decor,
    name: 'Cedar Garden Archway',
    subtitle: 'Vine-draped cedar pergola framing pathways',
    emoji: '⛩️',
    accentColorValue: 0xFF92400E,
  ),

  // Water Features
  GardenCatalogEntry(
    key: 'decor:fountain',
    isPlant: false,
    decorationType: DecorationType.fountain,
    category: GardenObjectCategory.water,
    name: 'Lotus Fountain',
    subtitle: 'Tiered stone basin with animated water arcs',
    emoji: '⛲',
    accentColorValue: 0xFF0284C7,
  ),
  GardenCatalogEntry(
    key: 'decor:birdbath',
    isPlant: false,
    decorationType: DecorationType.birdbath,
    category: GardenObjectCategory.water,
    name: 'Stone Birdbath',
    subtitle: 'Sculpted travertine bowl filled with clear water',
    emoji: '🕊️',
    accentColorValue: 0xFF0EA5E9,
  ),
];

List<GardenCatalogEntry> catalogEntriesForMode({required bool isPlantMode}) {
  return gardenPlaceableCatalog
      .where((entry) =>
          isPlantMode
              ? (entry.isPlant && entry.plantType != null)
              : (!entry.isPlant && entry.decorationType != null))
      .toList();
}

GardenCatalogEntry? catalogEntryForPlant(PlantType type, [String variety = '']) {
  final lowerVar = variety.toLowerCase();
  if (lowerVar.isNotEmpty) {
    for (final entry in gardenPlaceableCatalog) {
      if (entry.isPlant &&
          entry.plantType == type &&
          entry.variety.toLowerCase() == lowerVar) {
        return entry;
      }
    }
    for (final entry in gardenPlaceableCatalog) {
      if (entry.isPlant &&
          entry.plantType == type &&
          lowerVar.contains(entry.variety.toLowerCase())) {
        return entry;
      }
    }
  }
  for (final entry in gardenPlaceableCatalog) {
    if (entry.isPlant && entry.plantType == type) {
      return entry;
    }
  }
  return null;
}

GardenCatalogEntry catalogEntryForDecoration(DecorationType type) {
  for (final entry in gardenPlaceableCatalog) {
    if (!entry.isPlant && entry.decorationType == type) {
      return entry;
    }
  }
  return gardenPlaceableCatalog.last;
}

GardenCatalogEntry? catalogEntryFromPlacementToken(String token) {
  if (token.startsWith('plant:')) {
    final payload = token.substring(6);
    final parts = payload.split('|');
    final type = PlantType.values.firstWhere(
      (t) => t.name == parts.first,
      orElse: () => PlantType.flower,
    );
    final variety = parts.length > 1 ? parts[1] : '';
    return catalogEntryForPlant(type, variety);
  }
  if (token.startsWith('decor:')) {
    final typeStr = token.substring(6);
    final type = DecorationType.values.firstWhere(
      (d) => d.name == typeStr,
      orElse: () => DecorationType.lantern,
    );
    return catalogEntryForDecoration(type);
  }
  return null;
}

GardenObjectIdentity identifyPlant(GardenPlant plant) {
  final hint = '${plant.variety} ${plant.name}'.toLowerCase();
  for (final entry in gardenPlaceableCatalog) {
    if (entry.isPlant &&
        entry.plantType == plant.type &&
        hint.contains(entry.variety.toLowerCase())) {
      return GardenObjectIdentity(
        emoji: entry.emoji,
        displayName: plant.name.isNotEmpty ? plant.name : entry.name,
        category: entry.category,
        accentColorValue: entry.accentColorValue,
      );
    }
  }
  if (plant.type == PlantType.tree) {
    if (hint.contains('pine') || hint.contains('cypress')) {
      return GardenObjectIdentity(
        emoji: '🌲',
        displayName: plant.name.isNotEmpty ? plant.name : 'Cypress Pine Tree',
        category: GardenObjectCategory.trees,
        accentColorValue: 0xFF15803D,
      );
    }
    if (hint.contains('maple')) {
      return GardenObjectIdentity(
        emoji: '🍁',
        displayName: plant.name.isNotEmpty ? plant.name : 'Japanese Maple',
        category: GardenObjectCategory.trees,
        accentColorValue: 0xFFEA580C,
      );
    }
    return GardenObjectIdentity(
      emoji: '🌳',
      displayName: plant.name.isNotEmpty ? plant.name : 'Blossom Tree',
      category: GardenObjectCategory.trees,
      accentColorValue: 0xFF059669,
    );
  }

  final fallback = catalogEntryForPlant(plant.type);
  return GardenObjectIdentity(
    emoji: fallback?.emoji ?? '🌱',
    displayName: plant.name.isNotEmpty ? plant.name : (fallback?.name ?? 'Garden Plant'),
    category: fallback?.category ?? GardenObjectCategory.plants,
    accentColorValue: fallback?.accentColorValue ?? 0xFF10B981,
  );
}

GardenObjectIdentity identifyDecoration(GardenDecoration decor) {
  final entry = catalogEntryForDecoration(decor.type);
  return GardenObjectIdentity(
    emoji: entry.emoji,
    displayName: decor.name.isNotEmpty ? decor.name : entry.name,
    category: entry.category,
    accentColorValue: entry.accentColorValue,
  );
}

class GardenPlant {
  final String id;
  final PlantType type;
  final String name;
  final String variety;
  final double x; // 5% to 95%
  final double y; // 12% to 92%
  final double rotation; // degrees 0..360
  final double scale; // 0.65..1.65
  final int growthStage; // 1: Sprout, 2: Bud/Growing, 3: Full Bloom
  final double stageProgress; // 0 to 100%
  final DateTime? wateredAt;
  final int waterCount;
  final DateTime plantedAt;

  const GardenPlant({
    required this.id,
    required this.type,
    required this.name,
    this.variety = '',
    required this.x,
    required this.y,
    this.rotation = 0.0,
    this.scale = 1.0,
    required this.growthStage,
    required this.stageProgress,
    this.wateredAt,
    required this.waterCount,
    required this.plantedAt,
  });

  GardenPlant copyWith({
    String? id,
    PlantType? type,
    String? name,
    String? variety,
    double? x,
    double? y,
    double? rotation,
    double? scale,
    int? growthStage,
    double? stageProgress,
    DateTime? wateredAt,
    int? waterCount,
    DateTime? plantedAt,
  }) {
    return GardenPlant(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      variety: variety ?? this.variety,
      x: x ?? this.x,
      y: y ?? this.y,
      rotation: rotation ?? this.rotation,
      scale: scale ?? this.scale,
      growthStage: growthStage ?? this.growthStage,
      stageProgress: stageProgress ?? this.stageProgress,
      wateredAt: wateredAt ?? this.wateredAt,
      waterCount: waterCount ?? this.waterCount,
      plantedAt: plantedAt ?? this.plantedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'name': name,
      if (variety.isNotEmpty) 'variety': variety,
      'x': x,
      'y': y,
      'rotation': rotation,
      'scale': scale,
      'growthStage': growthStage,
      'stageProgress': stageProgress,
      'wateredAt': wateredAt?.toIso8601String(),
      'waterCount': waterCount,
      'plantedAt': plantedAt.toIso8601String(),
    };
  }

  factory GardenPlant.fromMap(Map<String, dynamic> map) {
    PlantType parsedType = PlantType.flower;
    for (final t in PlantType.values) {
      if (t.name == map['type']) {
        parsedType = t;
        break;
      }
    }

    return GardenPlant(
      id: map['id']?.toString() ?? 'plant-${DateTime.now().millisecondsSinceEpoch}',
      type: parsedType,
      name: map['name']?.toString() ?? 'Sanctuary Plant',
      variety: map['variety']?.toString() ?? '',
      x: (map['x'] as num?)?.toDouble() ?? 50.0,
      y: (map['y'] as num?)?.toDouble() ?? 50.0,
      rotation: (map['rotation'] as num?)?.toDouble() ?? 0.0,
      scale: (map['scale'] as num?)?.toDouble().clamp(0.65, 1.65) ?? 1.0,
      growthStage: (map['growthStage'] as num?)?.toInt().clamp(1, 3) ?? 1,
      stageProgress: (map['stageProgress'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 0.0,
      wateredAt: map['wateredAt'] != null ? DateTime.tryParse(map['wateredAt']) : null,
      waterCount: (map['waterCount'] as num?)?.toInt() ?? 0,
      plantedAt: map['plantedAt'] != null
          ? DateTime.tryParse(map['plantedAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  bool canWater() {
    if (wateredAt == null) return true;
    final diff = DateTime.now().difference(wateredAt!);
    return diff.inHours >= 2;
  }

  int waitMinutesRemaining() {
    if (wateredAt == null) return 0;
    final diff = DateTime.now().difference(wateredAt!);
    final remainingMinutes = 120 - diff.inMinutes;
    return max(0, remainingMinutes);
  }
}

class GardenDecoration {
  final String id;
  final DecorationType type;
  final String name;
  final double x;
  final double y;
  final double rotation; // degrees 0..360
  final double scale; // 0.65..1.65
  final DateTime placedAt;

  const GardenDecoration({
    required this.id,
    required this.type,
    required this.name,
    required this.x,
    required this.y,
    this.rotation = 0.0,
    this.scale = 1.0,
    required this.placedAt,
  });

  GardenDecoration copyWith({
    String? id,
    DecorationType? type,
    String? name,
    double? x,
    double? y,
    double? rotation,
    double? scale,
    DateTime? placedAt,
  }) {
    return GardenDecoration(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      x: x ?? this.x,
      y: y ?? this.y,
      rotation: rotation ?? this.rotation,
      scale: scale ?? this.scale,
      placedAt: placedAt ?? this.placedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'name': name,
      'x': x,
      'y': y,
      'rotation': rotation,
      'scale': scale,
      'placedAt': placedAt.toIso8601String(),
    };
  }

  factory GardenDecoration.fromMap(Map<String, dynamic> map) {
    DecorationType parsedType = DecorationType.lantern;
    for (final t in DecorationType.values) {
      if (t.name == map['type']) {
        parsedType = t;
        break;
      }
    }

    return GardenDecoration(
      id: map['id']?.toString() ?? 'decor-${DateTime.now().millisecondsSinceEpoch}',
      type: parsedType,
      name: map['name']?.toString() ?? 'Garden Decoration',
      x: (map['x'] as num?)?.toDouble() ?? 50.0,
      y: (map['y'] as num?)?.toDouble() ?? 50.0,
      rotation: (map['rotation'] as num?)?.toDouble() ?? 0.0,
      scale: (map['scale'] as num?)?.toDouble().clamp(0.65, 1.65) ?? 1.0,
      placedAt: map['placedAt'] != null
          ? DateTime.tryParse(map['placedAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class GardenStoryEvent {
  final String id;
  final DateTime timestamp;
  final String text;
  final String icon;
  final String category; // growth, care, decor, mindfulness

  const GardenStoryEvent({
    required this.id,
    required this.timestamp,
    required this.text,
    required this.icon,
    required this.category,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'timestamp': timestamp.toIso8601String(),
      'text': text,
      'icon': icon,
      'category': category,
    };
  }

  factory GardenStoryEvent.fromMap(Map<String, dynamic> map) {
    return GardenStoryEvent(
      id: map['id']?.toString() ?? 'story-${DateTime.now().millisecondsSinceEpoch}',
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp']) ?? DateTime.now()
          : DateTime.now(),
      text: map['text']?.toString() ?? 'Garden update',
      icon: map['icon']?.toString() ?? '🌱',
      category: map['category']?.toString() ?? 'growth',
    );
  }
}

class GardenChallenge {
  final String id;
  final String title;
  final String description;
  final int targetCount;
  final int currentCount;
  final int rewardXP;
  final bool completed;
  final String type; // water, plant, decorate, visit

  const GardenChallenge({
    required this.id,
    required this.title,
    required this.description,
    required this.targetCount,
    required this.currentCount,
    required this.rewardXP,
    required this.completed,
    required this.type,
  });
}

class DigitalGardenState {
  final String ownerUid;
  final List<GardenPlant> plants;
  final List<GardenDecoration> decorations;
  final GardenWeather weather;
  final String moodTheme;
  final bool showButterflies;
  final bool showBirds;
  final bool showRabbits;
  final bool showKoi;
  final int totalWaterCount;
  final int totalPlantCount;
  final List<GardenStoryEvent> weeklyStories;
  final String? lastCareDate;
  final List<String> claimedChallengeIds;
  final int lifetimeGardenXP;
  final int dailyXpEarned;
  final String? dailyXpDate;
  final GardenWellbeingState wellbeingState;
  final double wellbeingScore;
  final double flowerVitality;

  const DigitalGardenState({
    required this.ownerUid,
    required this.plants,
    required this.decorations,
    this.weather = GardenWeather.sunny,
    this.moodTheme = 'peaceful',
    this.showButterflies = true,
    this.showBirds = true,
    this.showRabbits = true,
    this.showKoi = true,
    this.totalWaterCount = 9,
    this.totalPlantCount = 3,
    this.weeklyStories = const [],
    this.lastCareDate,
    this.claimedChallengeIds = const [],
    this.lifetimeGardenXP = 0,
    this.dailyXpEarned = 0,
    this.dailyXpDate,
    this.wellbeingState = GardenWellbeingState.flourishing,
    this.wellbeingScore = 84.0,
    this.flowerVitality = 1.0,
  });

  int get dailyXpToday {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    return dailyXpDate == today ? dailyXpEarned : 0;
  }

  DigitalGardenState copyWith({
    String? ownerUid,
    List<GardenPlant>? plants,
    List<GardenDecoration>? decorations,
    GardenWeather? weather,
    String? moodTheme,
    bool? showButterflies,
    bool? showBirds,
    bool? showRabbits,
    bool? showKoi,
    int? totalWaterCount,
    int? totalPlantCount,
    List<GardenStoryEvent>? weeklyStories,
    String? lastCareDate,
    List<String>? claimedChallengeIds,
    int? lifetimeGardenXP,
    int? dailyXpEarned,
    String? dailyXpDate,
    GardenWellbeingState? wellbeingState,
    double? wellbeingScore,
    double? flowerVitality,
  }) {
    return DigitalGardenState(
      ownerUid: ownerUid ?? this.ownerUid,
      plants: plants ?? this.plants,
      decorations: decorations ?? this.decorations,
      weather: weather ?? this.weather,
      moodTheme: moodTheme ?? this.moodTheme,
      showButterflies: showButterflies ?? this.showButterflies,
      showBirds: showBirds ?? this.showBirds,
      showRabbits: showRabbits ?? this.showRabbits,
      showKoi: showKoi ?? this.showKoi,
      totalWaterCount: totalWaterCount ?? this.totalWaterCount,
      totalPlantCount: totalPlantCount ?? this.totalPlantCount,
      weeklyStories: weeklyStories ?? this.weeklyStories,
      lastCareDate: lastCareDate ?? this.lastCareDate,
      claimedChallengeIds: claimedChallengeIds ?? this.claimedChallengeIds,
      lifetimeGardenXP: lifetimeGardenXP ?? this.lifetimeGardenXP,
      dailyXpEarned: dailyXpEarned ?? this.dailyXpEarned,
      dailyXpDate: dailyXpDate ?? this.dailyXpDate,
      wellbeingState: wellbeingState ?? this.wellbeingState,
      wellbeingScore: wellbeingScore ?? this.wellbeingScore,
      flowerVitality: flowerVitality ?? this.flowerVitality,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'ownerUid': ownerUid,
      'plants': plants.map((p) => p.toMap()).toList(),
      'decorations': decorations.map((d) => d.toMap()).toList(),
      'weather': weather.name,
      'moodTheme': moodTheme,
      'showButterflies': showButterflies,
      'showBirds': showBirds,
      'showRabbits': showRabbits,
      'showKoi': showKoi,
      'totalWaterCount': totalWaterCount,
      'totalPlantCount': totalPlantCount,
      'weeklyStories': weeklyStories.map((s) => s.toMap()).toList(),
      'lastCareDate': lastCareDate,
      'claimedChallengeIds': claimedChallengeIds,
      'lifetimeGardenXP': lifetimeGardenXP,
      'dailyXpEarned': dailyXpEarned,
      'dailyXpDate': dailyXpDate,
      'wellbeingState': wellbeingState.name,
      'wellbeingScore': wellbeingScore,
      'flowerVitality': flowerVitality,
    };
  }

  factory DigitalGardenState.defaultState({String ownerUid = ''}) {
    final now = DateTime.now();
    return DigitalGardenState(
      ownerUid: ownerUid,
      plants: [
        GardenPlant(
          id: 'plant-default-1',
          type: PlantType.lavender,
          name: 'Sanctuary Lavender',
          x: 32,
          y: 52,
          growthStage: 2,
          stageProgress: 65,
          wateredAt: now.subtract(const Duration(hours: 3)),
          waterCount: 3,
          plantedAt: now.subtract(const Duration(days: 3)),
        ),
        GardenPlant(
          id: 'plant-default-2',
          type: PlantType.flower,
          name: 'Pastel Cosmos',
          x: 64,
          y: 60,
          growthStage: 3,
          stageProgress: 100,
          wateredAt: now.subtract(const Duration(hours: 6)),
          waterCount: 5,
          plantedAt: now.subtract(const Duration(days: 6)),
        ),
        GardenPlant(
          id: 'plant-default-3',
          type: PlantType.succulent,
          name: 'Mindful Jade',
          x: 48,
          y: 72,
          growthStage: 1,
          stageProgress: 35,
          wateredAt: null,
          waterCount: 1,
          plantedAt: now.subtract(const Duration(days: 1)),
        ),
      ],
      decorations: [
        GardenDecoration(
          id: 'decor-default-1',
          type: DecorationType.lantern,
          name: 'Stone Lantern',
          x: 20,
          y: 42,
          placedAt: now.subtract(const Duration(days: 4)),
        ),
        GardenDecoration(
          id: 'decor-default-2',
          type: DecorationType.stone,
          name: 'Zen River Stones',
          x: 78,
          y: 48,
          placedAt: now.subtract(const Duration(days: 2)),
        ),
      ],
      weather: GardenWeather.sunny,
      moodTheme: 'peaceful',
      showButterflies: true,
      showBirds: true,
      showRabbits: true,
      showKoi: true,
      totalWaterCount: 9,
      totalPlantCount: 3,
      weeklyStories: [
        GardenStoryEvent(
          id: 'story-1',
          timestamp: now.subtract(const Duration(days: 2)),
          text: 'Pastel Cosmos blossomed into full flower in your sanctuary.',
          icon: '🌸',
          category: 'growth',
        ),
        GardenStoryEvent(
          id: 'story-2',
          timestamp: now.subtract(const Duration(days: 1)),
          text: 'Stone Lantern placed near the lavender pathway.',
          icon: '🏮',
          category: 'decor',
        ),
      ],
      lastCareDate: null,
      claimedChallengeIds: const [],
      lifetimeGardenXP: 0,
    );
  }

  factory DigitalGardenState.fromMap(Map<String, dynamic> map, {String fallbackOwner = ''}) {
    GardenWeather parsedWeather = GardenWeather.sunny;
    for (final w in GardenWeather.values) {
      if (w.name == map['weather']) {
        parsedWeather = w;
        break;
      }
    }

    final rawPlants = map['plants'] as List<dynamic>? ?? [];
    final plants = rawPlants
        .map((p) => GardenPlant.fromMap(Map<String, dynamic>.from(p as Map)))
        .toList();

    final rawDecors = map['decorations'] as List<dynamic>? ?? [];
    final decorations = rawDecors
        .map((d) => GardenDecoration.fromMap(Map<String, dynamic>.from(d as Map)))
        .toList();

    final rawStories = map['weeklyStories'] as List<dynamic>? ?? [];
    final stories = rawStories
        .map((s) => GardenStoryEvent.fromMap(Map<String, dynamic>.from(s as Map)))
        .toList();

    GardenWellbeingState parsedWellbeingState = GardenWellbeingState.flourishing;
    for (final ws in GardenWellbeingState.values) {
      if (ws.name == map['wellbeingState']) {
        parsedWellbeingState = ws;
        break;
      }
    }
    final parsedWellbeingScore =
        (map['wellbeingScore'] as num?)?.toDouble() ?? 84.0;
    final parsedFlowerVitality =
        (map['flowerVitality'] as num?)?.toDouble() ??
            GardenWellbeingCalculator.vitalityForScore(parsedWellbeingScore);

    return DigitalGardenState(
      ownerUid: map['ownerUid']?.toString() ?? fallbackOwner,
      plants: map.containsKey('plants')
          ? plants
          : DigitalGardenState.defaultState(ownerUid: fallbackOwner).plants,
      decorations: map.containsKey('decorations')
          ? decorations
          : DigitalGardenState.defaultState(ownerUid: fallbackOwner).decorations,
      weather: parsedWeather,
      moodTheme: map['moodTheme']?.toString() ?? 'peaceful',
      showButterflies: map['showButterflies'] ?? true,
      showBirds: map['showBirds'] ?? true,
      showRabbits: map['showRabbits'] ?? true,
      showKoi: map['showKoi'] ?? true,
      totalWaterCount: (map['totalWaterCount'] as num?)?.toInt() ?? 0,
      totalPlantCount: (map['totalPlantCount'] as num?)?.toInt() ?? plants.length,
      weeklyStories: stories.isNotEmpty ? stories : DigitalGardenState.defaultState(ownerUid: fallbackOwner).weeklyStories,
      lastCareDate: map['lastCareDate']?.toString(),
      claimedChallengeIds: (map['claimedChallengeIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      lifetimeGardenXP: (map['lifetimeGardenXP'] as num?)?.toInt() ?? 0,
      dailyXpEarned: (map['dailyXpEarned'] as num?)?.toInt() ?? 0,
      dailyXpDate: map['dailyXpDate']?.toString(),
      wellbeingState: parsedWellbeingState,
      wellbeingScore: parsedWellbeingScore,
      flowerVitality: parsedFlowerVitality,
    );
  }
}

