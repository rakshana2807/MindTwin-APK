import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mindtwin_ai/features/garden/domain/garden_models.dart';
import 'package:mindtwin_ai/features/garden/presentation/screens/digital_garden_screen.dart';
import 'package:mindtwin_ai/features/garden/presentation/widgets/garden_3d_renderer.dart';
import 'package:mindtwin_ai/features/garden/presentation/widgets/garden_3d_scene_widget.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/repositories/garden_repository.dart';

MoodEntry _mood(
  String id, {
  String userId = 'user-1',
  String mood = 'Happy',
  int intensity = 8,
  int? stressLevel = 2,
  required DateTime timestamp,
}) {
  return MoodEntry(
    id: id,
    userId: userId,
    mood: mood,
    intensity: intensity,
    stressLevel: stressLevel,
    timestamp: timestamp,
  );
}

List<MoodEntry> _fiveCheckIns({
  required int positive,
  required int negative,
  int neutral = 0,
  String userId = 'user-1',
}) {
  final base = DateTime(2026, 12, 9, 12);
  final out = <MoodEntry>[];
  var idx = 0;
  for (var i = 0; i < positive; i++) {
    out.add(
      _mood(
        'pos-$idx',
        userId: userId,
        mood: i.isEven ? 'Happy' : 'Calm',
        intensity: 8,
        stressLevel: 2,
        timestamp: base.subtract(Duration(hours: idx)),
      ),
    );
    idx++;
  }
  for (var i = 0; i < negative; i++) {
    out.add(
      _mood(
        'neg-$idx',
        userId: userId,
        mood: i.isEven ? 'Stressed' : 'Sad',
        intensity: 2,
        stressLevel: 9,
        timestamp: base.subtract(Duration(hours: idx)),
      ),
    );
    idx++;
  }
  for (var i = 0; i < neutral; i++) {
    out.add(
      _mood(
        'neu-$idx',
        userId: userId,
        mood: 'Neutral',
        intensity: 5,
        stressLevel: 4,
        timestamp: base.subtract(Duration(hours: idx)),
      ),
    );
    idx++;
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('5-Check-in Automatic Garden State Calculation', () {
    test('1. Five positive check-ins -> Flourishing', () {
      final snap = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 5, negative: 0),
      );
      expect(snap.state, GardenWellbeingState.flourishing);
      expect(snap.positiveCount, 5);
      expect(snap.negativeCount, 0);
      expect(snap.vitality, greaterThanOrEqualTo(0.86));
    });

    test('2. Three positive + two negative -> Balanced', () {
      final snap = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 3, negative: 2),
      );
      expect(snap.state, GardenWellbeingState.balanced);
      expect(snap.positiveCount, 3);
      expect(snap.negativeCount, 2);
      expect(snap.vitality, inInclusiveRange(0.56, 0.80));
    });

    test('3. Two positive + three negative -> Wilting', () {
      final snap = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 2, negative: 3),
      );
      expect(snap.state, GardenWellbeingState.wilting);
      expect(snap.positiveCount, 2);
      expect(snap.negativeCount, 3);
      expect(snap.vitality, inInclusiveRange(0.24, 0.48));
    });

    test('4. Four negative + one positive -> Severely Wilted', () {
      final snap = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 1, negative: 4),
      );
      expect(snap.state, GardenWellbeingState.severelyWilted);
      expect(snap.positiveCount, 1);
      expect(snap.negativeCount, 4);
      expect(snap.vitality, lessThanOrEqualTo(0.16));
    });

    test('5. Five negative -> Severely Wilted', () {
      final snap = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 0, negative: 5),
      );
      expect(snap.state, GardenWellbeingState.severelyWilted);
      expect(snap.negativeCount, 5);
      expect(snap.vitality, lessThanOrEqualTo(0.10));
    });

    test('6. Neutral check-ins are not counted as negative', () {
      final posWithNeutral = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 3, negative: 0, neutral: 2),
      );
      expect(posWithNeutral.negativeCount, 0);
      expect(posWithNeutral.neutralCount, 2);
      expect(posWithNeutral.state, GardenWellbeingState.flourishing);

      final allNeutral = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 0, negative: 0, neutral: 5),
      );
      expect(allNeutral.negativeCount, 0);
      expect(allNeutral.state, GardenWellbeingState.balanced);

      final mixedWithNeutral = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 2, negative: 2, neutral: 1),
      );
      expect(mixedWithNeutral.negativeCount, 2);
      expect(mixedWithNeutral.state, GardenWellbeingState.balanced);
    });

    test('7. Fewer than five check-ins are handled accurately without fabricating', () {
      final twoPos = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 2, negative: 0),
      );
      expect(twoPos.analyzedCount, 2);
      expect(twoPos.state, GardenWellbeingState.flourishing);

      final onePosOneNeg = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 1, negative: 1),
      );
      expect(onePosOneNeg.analyzedCount, 2);
      expect(onePosOneNeg.state, GardenWellbeingState.balanced);

      final threeNegOnly = GardenWellbeingCalculator.calculate(
        moods: _fiveCheckIns(positive: 0, negative: 3),
      );
      expect(threeNegOnly.analyzedCount, 3);
      expect(threeNegOnly.state, GardenWellbeingState.wilting);
    });

    test('8. No check-ins use gentle default garden appearance', () {
      final snap = GardenWellbeingCalculator.calculate(moods: const []);
      expect(snap.analyzedCount, 0);
      expect(snap.state, GardenWellbeingState.flourishing);
      expect(snap.vitality, greaterThanOrEqualTo(0.86));
    });

    test('13. All four flower states have clearly separated visual vitality parameters', () {
      final vFlourishing =
          GardenWellbeingCalculator.calculate(moods: _fiveCheckIns(positive: 5, negative: 0)).vitality;
      final vBalanced =
          GardenWellbeingCalculator.calculate(moods: _fiveCheckIns(positive: 3, negative: 2)).vitality;
      final vWilting =
          GardenWellbeingCalculator.calculate(moods: _fiveCheckIns(positive: 2, negative: 3)).vitality;
      final vSevere =
          GardenWellbeingCalculator.calculate(moods: _fiveCheckIns(positive: 0, negative: 5)).vitality;

      expect(vFlourishing - vBalanced, greaterThanOrEqualTo(0.20));
      expect(vBalanced - vWilting, greaterThanOrEqualTo(0.20));
      expect(vWilting - vSevere, greaterThanOrEqualTo(0.20));
    });
  });

  group('Automatic Sync, Persistence & User Isolation', () {
    test('9. New mood check-in automatically updates the garden', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'uid-auto-sync'),
        ],
      );
      addTearDown(container.dispose);

      await container.read(gardenStateProvider.notifier).loadGarden();
      final moodCtrl = container.read(moodEntriesProvider.notifier);

      // Save 3 negative check-ins -> automatically transitions to Wilting
      for (int i = 0; i < 3; i++) {
        await moodCtrl.addMood(
          mood: 'Stressed',
          intensity: 2,
          stressLevel: 9,
        );
      }

      final wiltedGarden = container.read(gardenStateProvider).valueOrNull!;
      expect(wiltedGarden.wellbeingState, GardenWellbeingState.wilting);

      // Save 2 more negative check-ins (5 recent negative) -> Severely Wilted
      for (int i = 0; i < 2; i++) {
        await moodCtrl.addMood(
          mood: 'Sad',
          intensity: 1,
          stressLevel: 10,
        );
      }
      final severeGarden = container.read(gardenStateProvider).valueOrNull!;
      expect(severeGarden.wellbeingState, GardenWellbeingState.severelyWilted);

      // Save 5 positive check-ins -> recovers automatically to Flourishing
      for (int i = 0; i < 5; i++) {
        await moodCtrl.addMood(
          mood: 'Happy',
          intensity: 9,
          stressLevel: 1,
        );
      }
      final recoveredGarden = container.read(gardenStateProvider).valueOrNull!;
      expect(recoveredGarden.wellbeingState, GardenWellbeingState.flourishing);
    });

    test('10 & 11. Garden state persists after reopening and isolates per UID', () async {
      final repo = GardenRepository();
      final alphaMoods = _fiveCheckIns(
        positive: 1,
        negative: 4,
        userId: 'uid-alpha',
      );

      final syncedAlpha = await repo.syncWellbeingState(
        'uid-alpha',
        moods: alphaMoods,
      );
      expect(syncedAlpha.wellbeingState, GardenWellbeingState.severelyWilted);

      // Reopen for uid-alpha
      final reopenedAlpha = await repo.getGardenState('uid-alpha');
      expect(reopenedAlpha.wellbeingState, GardenWellbeingState.severelyWilted);
      expect(
        reopenedAlpha.flowerVitality,
        closeTo(syncedAlpha.flowerVitality, 0.001),
      );

      // Separate user uid-beta remains isolated
      final reopenedBeta = await repo.getGardenState('uid-beta');
      expect(reopenedBeta.wellbeingState, GardenWellbeingState.flourishing);
    });
  });

  group('Production UI & Garden Interactions', () {
    testWidgets(
      '12 & 14. Manual state selection is unavailable in production and garden editing works across all states',
      (tester) async {
        final baseState = DigitalGardenState.defaultState(ownerUid: 'ui-prod');

        // Verify Garden3DRenderer renders all 4 vitality levels without errors
        for (final vitality in [1.0, 0.64, 0.36, 0.02]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 360,
                  height: 360,
                  child: CustomPaint(
                    painter: Garden3DRenderer(
                      gardenState: baseState,
                      camera: const GardenCamera3D(),
                      timeSeconds: 0.5,
                      wateringProgress: 0.0,
                      flowerVitality: vitality,
                      hitTargetsOut: <ProjectedHitTarget>[],
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        }

        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => 'ui-prod'),
          ],
        );
        addTearDown(container.dispose);

        await GardenRepository().saveGardenState(
          baseState.copyWith(
            wellbeingState: GardenWellbeingState.wilting,
            wellbeingScore: 36.0,
            flowerVitality: 0.36,
          ),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(body: DigitalGardenScreen()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 200));

        // Indicator visible, manual dev controls absent on non-web/production
        expect(find.byKey(const Key('garden_wellbeing_indicator')), findsOneWidget);
        expect(find.byKey(const Key('garden_web_preview_controls')), findsNothing);
        expect(find.text('Wilting'), findsOneWidget);
        expect(find.text('Severely Wilted'), findsNothing);

        // Existing Edit Mode interaction continues working
        await tester.tap(find.text('Edit'));
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('Garden Edit Mode'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('3D Garden Touch Gesture Navigation (Pan, Twist Rotate, Pinch Zoom)', () {
    GardenCamera3D readCamera(WidgetTester tester) {
      final paints = tester.widgetList<CustomPaint>(find.byType(CustomPaint));
      for (final cp in paints) {
        if (cp.painter is Garden3DRenderer) {
          return (cp.painter! as Garden3DRenderer).camera;
        }
      }
      throw StateError('Garden3DRenderer CustomPaint not found');
    }

    testWidgets(
      'supports 4-direction natural panning, clockwise/anticlockwise 2-finger rotation, pinch zoom, and state retention',
      (tester) async {
        final state = DigitalGardenState.defaultState(ownerUid: 'gesture-test');
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 400,
                child: Garden3DSceneWidget(
                  gardenState: state,
                  richnessLevel: 3,
                  onSelectPlant: (_) {},
                  onSelectDecoration: (_) {},
                  onPlaceObject: (_, __) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final center = tester.getCenter(find.byType(Garden3DSceneWidget));
        final initialCam = readCamera(tester);

        // 1. One-finger pan in all 4 directions (natural drag: finger left -> target shifts right so garden moves left)
        await tester.dragFrom(center, const Offset(-80, 0));
        await tester.pump();
        final afterLeftPan = readCamera(tester);
        expect(afterLeftPan.target.x, greaterThan(initialCam.target.x));

        await tester.dragFrom(center, const Offset(160, 0));
        await tester.pump();
        final afterRightPan = readCamera(tester);
        expect(afterRightPan.target.x, lessThan(afterLeftPan.target.x));

        await tester.dragFrom(center, const Offset(0, -80));
        await tester.pump();
        final afterUpPan = readCamera(tester);
        expect(afterUpPan.target.z, isNot(equals(afterRightPan.target.z)));

        await tester.dragFrom(center, const Offset(0, 120));
        await tester.pump();
        final afterDownPan = readCamera(tester);
        expect(afterDownPan.target.z, isNot(equals(afterUpPan.target.z)));

        // 2 & 3 & 4 & 5. Simultaneous two-finger pinch zoom + clockwise rotation
        final f1 = await tester.startGesture(center + const Offset(-60, 0), pointer: 10);
        final f2 = await tester.startGesture(center + const Offset(60, 0), pointer: 11);
        await tester.pump();

        // Pinch outward (zoom in) + rotate clockwise
        await f1.moveTo(center + const Offset(-90, -45));
        await f2.moveTo(center + const Offset(90, 45));
        await tester.pump();
        final afterPinchInCw = readCamera(tester);
        expect(afterPinchInCw.distance, lessThan(afterDownPan.distance));
        expect(afterPinchInCw.azimuth, greaterThan(afterDownPan.azimuth));

        // Rotate anticlockwise + pinch inward (zoom out)
        await f1.moveTo(center + const Offset(-45, 35));
        await f2.moveTo(center + const Offset(45, -35));
        await tester.pump();
        final afterPinchOutCcw = readCamera(tester);
        expect(afterPinchOutCcw.distance, greaterThan(afterPinchInCw.distance));
        expect(afterPinchOutCcw.azimuth, lessThan(afterPinchInCw.azimuth));

        // 6 & 7. Lift fingers and verify retained state, then start a new gesture
        await f1.up();
        await f2.up();
        await tester.pump(const Duration(milliseconds: 50));
        final retainedCam = readCamera(tester);
        expect(retainedCam.distance, closeTo(afterPinchOutCcw.distance, 0.001));
        expect(retainedCam.azimuth, closeTo(afterPinchOutCcw.azimuth, 0.001));
        expect(retainedCam.target.x, closeTo(afterPinchOutCcw.target.x, 0.001));
        expect(retainedCam.target.z, closeTo(afterPinchOutCcw.target.z, 0.001));

        // Start a fresh pan gesture after lifting fingers
        await tester.dragFrom(center, const Offset(-50, 0));
        await tester.pump();
        final afterSecondGesture = readCamera(tester);
        expect(afterSecondGesture.target.x, isNot(equals(retainedCam.target.x)));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
