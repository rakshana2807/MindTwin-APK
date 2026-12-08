import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/features/activities/domain/activity_models.dart';
import 'package:mindtwin_ai/features/gamification/domain/gamification_models.dart';
import 'package:mindtwin_ai/features/garden/domain/garden_models.dart';

void main() {
  group('Digital Garden Models & Logic Tests', () {
    test('plantCatalog contains curated seed varieties with valid attributes', () {
      expect(plantCatalog.length, 5);
      final types = plantCatalog.map((p) => p.type).toList();
      expect(types, containsAll([
        PlantType.lavender,
        PlantType.flower,
        PlantType.sunflower,
        PlantType.tree,
        PlantType.succulent,
      ]));

      for (final seed in plantCatalog) {
        expect(seed.name, isNotEmpty);
        expect(seed.colorHex, startsWith('#'));
        expect(seed.bloomEmoji, isNotEmpty);
      }
    });

    test('decorationCatalog contains zen elements', () {
      expect(decorationCatalog.length, greaterThanOrEqualTo(2));
      for (final dec in decorationCatalog) {
        expect(dec.name, isNotEmpty);
        expect(dec.symbol, isNotEmpty);
      }
    });

    test('DigitalGardenState defaultState initializes with 3 plants and starter decorations', () {
      final state = DigitalGardenState.defaultState(ownerUid: 'test_user_42');

      expect(state.ownerUid, 'test_user_42');
      expect(state.plants.length, 3);
      expect(state.decorations.length, 2);
      expect(state.weather, GardenWeather.sunny);
      expect(state.weeklyStories.length, 2);
    });

    test('DigitalGardenState serializes and deserializes to Map with full fidelity', () {
      final original = DigitalGardenState.defaultState(ownerUid: 'test_user_99');
      final map = original.toMap();
      final restored = DigitalGardenState.fromMap(map, fallbackOwner: 'test_user_99');

      expect(restored.ownerUid, original.ownerUid);
      expect(restored.plants.length, original.plants.length);
      expect(restored.decorations.length, original.decorations.length);
      expect(restored.weather, original.weather);
      expect(restored.plants.first.name, original.plants.first.name);
      expect(restored.weeklyStories.first.id, original.weeklyStories.first.id);
    });

    test('GardenPlant accurately tracks growth stages and stageProgress', () {
      final sprout = GardenPlant(
        id: 'p1',
        type: PlantType.lavender,
        name: 'Lavender',
        x: 30,
        y: 40,
        growthStage: 1,
        stageProgress: 25.0,
        waterCount: 1,
        plantedAt: DateTime.now(),
      );
      expect(sprout.growthStage, 1);
      expect(sprout.stageProgress, 25.0);

      final budding = sprout.copyWith(growthStage: 2, stageProgress: 60.0);
      expect(budding.growthStage, 2);
      expect(budding.stageProgress, 60.0);

      final blooming = sprout.copyWith(growthStage: 3, stageProgress: 100.0);
      expect(blooming.growthStage, 3);
      expect(blooming.stageProgress, 100.0);
    });

    test('GardenPlant respects 2-hour care rate limit', () {
      final justWatered = GardenPlant(
        id: 'p1',
        type: PlantType.lavender,
        name: 'Lavender',
        x: 30,
        y: 40,
        growthStage: 1,
        stageProgress: 30.0,
        waterCount: 2,
        plantedAt: DateTime.now().subtract(const Duration(hours: 5)),
        wateredAt: DateTime.now().subtract(const Duration(minutes: 30)),
      );

      expect(justWatered.canWater(), false);
      expect(justWatered.waitMinutesRemaining(), greaterThan(0));

      final readyToWater = justWatered.copyWith(
        wateredAt: DateTime.now().subtract(const Duration(hours: 3)),
      );
      expect(readyToWater.canWater(), true);
      expect(readyToWater.waitMinutesRemaining(), 0);
    });
  });

  group('Activities Hub Models & Catalog Tests', () {
    test('Activity catalog has exact 14 curated practices covering retained categories', () {
      expect(activityCatalog.length, 14);

      final categories = activityCatalog.map((a) => a.category).toSet();
      expect(categories, containsAll([
        'calming',
        'creative',
        'games',
        'focus',
        'reflection',
      ]));
      expect(categories.contains('rest'), isFalse);

      // Verify all 14 final activities and absence of the 5 removed ones
      final ids = activityCatalog.map((a) => a.id).toList();
      expect(ids.toSet().length, 14);
      expect(ids, containsAll([
        'memory-matrix',
        'pattern-architect',
        'focus-switch',
        'logic-escape',
        'calm-flow',
        'mindful-bubble-pop',
        'memory-match',
        'pattern-puzzle',
        'cloud-drawing',
        'emotion-recognition',
        'gentle-focus',
        'focus-meditation',
        'reflective-journaling',
        'constructive-reframe',
      ]));
      expect(
        ids.any((id) => const {
              'guided-breathing',
              'creative-expression',
              'story-time',
              'gratitude-practice',
              'sleep-wind-down',
            }.contains(id)),
        isFalse,
      );
    });

    test('ActivityCompletionRecord serializes and deserializes accurately with feedback', () {
      final record = ActivityCompletionRecord(
        id: 'rec_101',
        activityId: 'focus-meditation',
        activityTitle: 'Focus & Meditation',
        completedAt: DateTime(2026, 11, 15, 10, 0),
        durationSeconds: 180,
        userFeedback: 'helpful',
        feedbackNote: 'Felt calm and present.',
      );

      final map = record.toMap();
      final restored = ActivityCompletionRecord.fromMap(map);

      expect(restored.id, record.id);
      expect(restored.activityId, record.activityId);
      expect(restored.durationSeconds, 180);
      expect(restored.userFeedback, 'helpful');
      expect(restored.feedbackNote, 'Felt calm and present.');
    });
  });

  group('Gamification & Digital Twin Evolution Tests', () {
    test('Level calculation matches website tiered thresholds', () {
      // Level 1: 0 - 149 XP
      final l1 = computeLevelInfo(50);
      expect(l1.level, 1);
      expect(l1.title, 'Mindful Explorer');

      // Level 2: 150 - 399 XP
      final l2 = computeLevelInfo(200);
      expect(l2.level, 2);
      expect(l2.title, 'Self-Aware Seeker');

      // Level 3: 400 - 799 XP
      final l3 = computeLevelInfo(500);
      expect(l3.level, 3);
      expect(l3.title, 'Grounded Practitioner');

      // Level 4: 800 - 1399 XP
      final l4 = computeLevelInfo(900);
      expect(l4.level, 4);
      expect(l4.title, 'Emotional Alchemist');

      // Level 5: 1400 - 2199 XP
      final l5 = computeLevelInfo(1500);
      expect(l5.level, 5);
      expect(l5.title, 'Resilient Navigator');

      // Level 6: 2200+ XP
      final l6 = computeLevelInfo(2500);
      expect(l6.level, 6);
      expect(l6.title, 'Holistic Sage');
    });

    test('Evolution stages advance accurately according to check-in counts', () {
      expect(computeEvolutionStage(1, 0.7).stage, 1);
      expect(computeEvolutionStage(1, 0.7).stageName, 'Seed of Awareness');

      expect(computeEvolutionStage(5, 0.7).stage, 2);
      expect(computeEvolutionStage(5, 0.7).stageName, 'Calibrating Essence');

      expect(computeEvolutionStage(12, 0.7).stage, 3);
      expect(computeEvolutionStage(12, 0.7).stageName, 'Harmonized Twin');

      expect(computeEvolutionStage(22, 0.7).stage, 4);
      expect(computeEvolutionStage(22, 0.7).stageName, 'Luminous Companion');
    });
  });
}
