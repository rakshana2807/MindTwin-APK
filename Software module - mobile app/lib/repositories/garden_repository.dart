import 'dart:math';
import '../features/digital_twin/domain/digital_twin_model.dart';
import '../features/garden/domain/garden_models.dart';
import '../features/mood_tracking/domain/mood_entry_model.dart';
import '../services/firebase/firestore_service.dart';

class GardenRepository {
  Future<DigitalGardenState> getGardenState(String userId) async {
    final raw = await FirestoreService.getGardenState(userId);
    if (raw == null) {
      final defaultState = DigitalGardenState.defaultState(ownerUid: userId);
      await FirestoreService.saveGardenState(userId, defaultState.toMap());
      return defaultState;
    }
    return DigitalGardenState.fromMap(raw, fallbackOwner: userId);
  }

  Future<void> saveGardenState(DigitalGardenState state) async {
    await FirestoreService.saveGardenState(state.ownerUid, state.toMap());
  }

  Future<DigitalGardenState> waterPlant(String userId, String plantId) async {
    final state = await getGardenState(userId);
    final plantIndex = state.plants.indexWhere((p) => p.id == plantId);
    if (plantIndex == -1) return state;

    final plant = state.plants[plantIndex];
    if (!plant.canWater()) {
      return state;
    }

    final nextProgress = plant.stageProgress + 35.0;
    int nextStage = plant.growthStage;
    double stageRollover = nextProgress;
    String? growthEvent;

    if (nextProgress >= 100.0 && plant.growthStage < 3) {
      nextStage = plant.growthStage + 1;
      stageRollover = 0.0;
      growthEvent = '${plant.name} advanced to Stage $nextStage!';
    }

    final updatedPlant = plant.copyWith(
      growthStage: nextStage,
      stageProgress: min(100.0, stageRollover),
      wateredAt: DateTime.now(),
      waterCount: plant.waterCount + 1,
    );

    final updatedPlants = List<GardenPlant>.from(state.plants);
    updatedPlants[plantIndex] = updatedPlant;

    final newStory = GardenStoryEvent(
      id: 'story-${DateTime.now().microsecondsSinceEpoch}',
      timestamp: DateTime.now(),
      text: growthEvent ?? 'Watered ${plant.name}. Hydration restored.',
      icon: '💧',
      category: 'care',
    );

    final updatedStories = [newStory, ...state.weeklyStories.take(19)];

    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    final updatedState = state.copyWith(
      plants: updatedPlants,
      totalWaterCount: state.totalWaterCount + 1,
      lastCareDate: todayKey,
      weeklyStories: updatedStories,
      lifetimeGardenXP: state.lifetimeGardenXP + 10,
      dailyXpEarned: state.dailyXpToday + 10,
      dailyXpDate: todayKey,
    );

    await saveGardenState(updatedState);
    return updatedState;
  }

  Future<DigitalGardenState> plantSeed(
    String userId,
    PlantType type,
    double x,
    double y, {
    String variety = '',
    double rotation = 0.0,
    double scale = 1.0,
  }) async {
    final state = await getGardenState(userId);
    final catalogItem = plantCatalog.firstWhere(
      (p) => p.type == type,
      orElse: () => plantCatalog.first,
    );

    final newPlant = GardenPlant(
      id: 'plant-${DateTime.now().microsecondsSinceEpoch}',
      type: type,
      name: variety.isNotEmpty ? variety : catalogItem.name,
      variety: variety,
      x: x.clamp(8.0, 92.0),
      y: y.clamp(12.0, 88.0),
      rotation: rotation,
      scale: scale.clamp(0.65, 1.65),
      growthStage: 1,
      stageProgress: 0.0,
      waterCount: 0,
      plantedAt: DateTime.now(),
    );

    final newStory = GardenStoryEvent(
      id: 'story-${DateTime.now().microsecondsSinceEpoch}',
      timestamp: DateTime.now(),
      text: 'Planted new ${newPlant.name} seed in your sanctuary.',
      icon: '🌱',
      category: 'growth',
    );

    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    final updatedState = state.copyWith(
      plants: [...state.plants, newPlant],
      totalPlantCount: state.totalPlantCount + 1,
      weeklyStories: [newStory, ...state.weeklyStories.take(19)],
      lifetimeGardenXP: state.lifetimeGardenXP + 15,
      dailyXpEarned: state.dailyXpToday + 15,
      dailyXpDate: todayKey,
    );

    await saveGardenState(updatedState);
    return updatedState;
  }

  Future<DigitalGardenState> placeDecoration(
    String userId,
    DecorationType type,
    double x,
    double y, {
    double rotation = 0.0,
    double scale = 1.0,
  }) async {
    final state = await getGardenState(userId);
    final catalogItem = decorationCatalog.firstWhere(
      (d) => d.type == type,
      orElse: () => decorationCatalog.first,
    );

    final newDecor = GardenDecoration(
      id: 'decor-${DateTime.now().microsecondsSinceEpoch}',
      type: type,
      name: catalogItem.name,
      x: x.clamp(8.0, 92.0),
      y: y.clamp(12.0, 88.0),
      rotation: rotation,
      scale: scale.clamp(0.65, 1.65),
      placedAt: DateTime.now(),
    );

    final newStory = GardenStoryEvent(
      id: 'story-${DateTime.now().microsecondsSinceEpoch}',
      timestamp: DateTime.now(),
      text: 'Placed ${newDecor.name} ${catalogItem.symbol} in the sanctuary.',
      icon: '🏮',
      category: 'decor',
    );

    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    final updatedState = state.copyWith(
      decorations: [...state.decorations, newDecor],
      weeklyStories: [newStory, ...state.weeklyStories.take(19)],
      lifetimeGardenXP: state.lifetimeGardenXP + 10,
      dailyXpEarned: state.dailyXpToday + 10,
      dailyXpDate: todayKey,
    );

    await saveGardenState(updatedState);
    return updatedState;
  }

  /// Commits full 3D Edit Mode changes (moves, rotations, scaling, additions, removals)
  /// while preserving watering cooldowns, XP, and progression milestones.
  Future<DigitalGardenState> commitEditedLayout(
    String userId, {
    required List<GardenPlant> plants,
    required List<GardenDecoration> decorations,
  }) async {
    final state = await getGardenState(userId);
    final addedPlants = max(0, plants.length - state.plants.length);
    final addedDecors = max(0, decorations.length - state.decorations.length);
    final bonusXP = (addedPlants * 15) + (addedDecors * 10);

    final newStory = GardenStoryEvent(
      id: 'story-${DateTime.now().microsecondsSinceEpoch}',
      timestamp: DateTime.now(),
      text: 'Updated sanctuary arrangement (${plants.length} plants, ${decorations.length} items).',
      icon: '🏡',
      category: 'decor',
    );

    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    final updatedState = state.copyWith(
      plants: plants,
      decorations: decorations,
      totalPlantCount: max(state.totalPlantCount, plants.length),
      weeklyStories: [newStory, ...state.weeklyStories.take(19)],
      lifetimeGardenXP: state.lifetimeGardenXP + bonusXP,
      dailyXpEarned: state.dailyXpToday + bonusXP,
      dailyXpDate: todayKey,
    );

    await saveGardenState(updatedState);
    return updatedState;
  }

  Future<DigitalGardenState> updatePlantTransform(
    String userId,
    String plantId, {
    double? x,
    double? y,
    double? rotation,
    double? scale,
  }) async {
    final state = await getGardenState(userId);
    final idx = state.plants.indexWhere((p) => p.id == plantId);
    if (idx == -1) return state;

    final updatedList = List<GardenPlant>.from(state.plants);
    final current = updatedList[idx];
    updatedList[idx] = current.copyWith(
      x: x?.clamp(8.0, 92.0),
      y: y?.clamp(12.0, 88.0),
      rotation: rotation != null ? (rotation % 360 + 360) % 360 : null,
      scale: scale?.clamp(0.65, 1.65),
    );
    final updatedState = state.copyWith(plants: updatedList);
    await saveGardenState(updatedState);
    return updatedState;
  }

  Future<DigitalGardenState> updateDecorationTransform(
    String userId,
    String decorId, {
    double? x,
    double? y,
    double? rotation,
    double? scale,
  }) async {
    final state = await getGardenState(userId);
    final idx = state.decorations.indexWhere((d) => d.id == decorId);
    if (idx == -1) return state;

    final updatedList = List<GardenDecoration>.from(state.decorations);
    final current = updatedList[idx];
    updatedList[idx] = current.copyWith(
      x: x?.clamp(8.0, 92.0),
      y: y?.clamp(12.0, 88.0),
      rotation: rotation != null ? (rotation % 360 + 360) % 360 : null,
      scale: scale?.clamp(0.65, 1.65),
    );
    final updatedState = state.copyWith(decorations: updatedList);
    await saveGardenState(updatedState);
    return updatedState;
  }

  Future<DigitalGardenState> removePlant(String userId, String plantId) async {
    final state = await getGardenState(userId);
    final removed = state.plants.where((p) => p.id == plantId).toList();
    if (removed.isEmpty) return state;

    final updatedPlants = state.plants.where((p) => p.id != plantId).toList();
    final story = GardenStoryEvent(
      id: 'story-${DateTime.now().microsecondsSinceEpoch}',
      timestamp: DateTime.now(),
      text: 'Removed ${removed.first.name} from the garden.',
      icon: '🌿',
      category: 'care',
    );
    final updatedState = state.copyWith(
      plants: updatedPlants,
      weeklyStories: [story, ...state.weeklyStories.take(19)],
    );
    await saveGardenState(updatedState);
    return updatedState;
  }

  Future<DigitalGardenState> removeDecoration(
      String userId, String decorId) async {
    final state = await getGardenState(userId);
    final removed = state.decorations.where((d) => d.id == decorId).toList();
    if (removed.isEmpty) return state;

    final updatedDecors =
        state.decorations.where((d) => d.id != decorId).toList();
    final story = GardenStoryEvent(
      id: 'story-${DateTime.now().microsecondsSinceEpoch}',
      timestamp: DateTime.now(),
      text: 'Removed ${removed.first.name} from the garden.',
      icon: '🏡',
      category: 'decor',
    );
    final updatedState = state.copyWith(
      decorations: updatedDecors,
      weeklyStories: [story, ...state.weeklyStories.take(19)],
    );
    await saveGardenState(updatedState);
    return updatedState;
  }

  Future<DigitalGardenState> setWeather(
    String userId,
    GardenWeather weather,
  ) async {
    final state = await getGardenState(userId);
    final updatedState = state.copyWith(weather: weather);
    await saveGardenState(updatedState);
    return updatedState;
  }

  Future<DigitalGardenState> claimChallenge(
    String userId,
    String challengeId,
    int rewardXP,
  ) async {
    final state = await getGardenState(userId);
    if (state.claimedChallengeIds.contains(challengeId)) return state;

    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    final updatedState = state.copyWith(
      claimedChallengeIds: [...state.claimedChallengeIds, challengeId],
      lifetimeGardenXP: state.lifetimeGardenXP + rewardXP,
      dailyXpEarned: state.dailyXpToday + rewardXP,
      dailyXpDate: todayKey,
    );

    await saveGardenState(updatedState);
    return updatedState;
  }

  Future<DigitalGardenState> recordWellnessBoost(
    String userId, {
    required String reason,
    int xp = 10,
    String icon = '✨',
    String category = 'care',
  }) async {
    final state = await getGardenState(userId);
    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    final updatedPlants = List<GardenPlant>.from(state.plants);
    if (updatedPlants.isNotEmpty) {
      updatedPlants.sort((a, b) => a.growthStage.compareTo(b.growthStage));
      final target = updatedPlants.first;
      final nextProgress = target.stageProgress + 12.0;
      int nextStage = target.growthStage;
      double rollover = nextProgress;
      if (nextProgress >= 100.0 && target.growthStage < 3) {
        nextStage = target.growthStage + 1;
        rollover = 0.0;
      }
      final idx = state.plants.indexWhere((p) => p.id == target.id);
      if (idx != -1) {
        final fullList = List<GardenPlant>.from(state.plants);
        fullList[idx] = target.copyWith(
          growthStage: nextStage,
          stageProgress: min(100.0, rollover),
        );
        final story = GardenStoryEvent(
          id: 'story-${DateTime.now().microsecondsSinceEpoch}',
          timestamp: DateTime.now(),
          text: reason,
          icon: icon,
          category: category,
        );
        final updatedState = state.copyWith(
          plants: fullList,
          lastCareDate: todayKey,
          weeklyStories: [story, ...state.weeklyStories.take(19)],
          lifetimeGardenXP: state.lifetimeGardenXP + xp,
          dailyXpEarned: state.dailyXpToday + xp,
          dailyXpDate: todayKey,
        );
        await saveGardenState(updatedState);
        return updatedState;
      }
    }

    final story = GardenStoryEvent(
      id: 'story-${DateTime.now().microsecondsSinceEpoch}',
      timestamp: DateTime.now(),
      text: reason,
      icon: icon,
      category: category,
    );
    final updatedState = state.copyWith(
      weeklyStories: [story, ...state.weeklyStories.take(19)],
      lifetimeGardenXP: state.lifetimeGardenXP + xp,
      dailyXpEarned: state.dailyXpToday + xp,
      dailyXpDate: todayKey,
    );
    await saveGardenState(updatedState);
    return updatedState;
  }

  /// Computes and persists the adaptive flower wellbeing state for [userId].
  Future<DigitalGardenState> syncWellbeingState(
    String userId, {
    required List<MoodEntry> moods,
    DigitalTwinModel? twin,
    int activityCount = 0,
  }) async {
    final state = await getGardenState(userId);
    final snapshot = GardenWellbeingCalculator.calculate(
      moods: moods,
      twin: twin,
      activityCount: activityCount,
      previousSmoothedScore: state.wellbeingScore,
    );
    final updatedState = state.copyWith(
      wellbeingState: snapshot.state,
      wellbeingScore: snapshot.score,
      flowerVitality: snapshot.vitality,
    );
    await saveGardenState(updatedState);
    return updatedState;
  }
}
