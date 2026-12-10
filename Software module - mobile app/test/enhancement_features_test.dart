import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mindtwin_ai/features/activities/domain/activity_models.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/focus_meditation_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/gentle_focus_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/memory_match_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/reflective_journaling_widget.dart';
import 'package:mindtwin_ai/features/digital_twin/domain/digital_twin_model.dart';
import 'package:mindtwin_ai/features/garden/domain/garden_models.dart';
import 'package:mindtwin_ai/features/garden/presentation/screens/digital_garden_screen.dart';
import 'package:mindtwin_ai/features/garden/presentation/widgets/garden_3d_renderer.dart';
import 'package:mindtwin_ai/features/garden/presentation/widgets/garden_3d_scene_widget.dart';
import 'package:mindtwin_ai/features/insights/domain/wellness_report_model.dart';
import 'package:mindtwin_ai/features/insights/presentation/widgets/report_summary_card.dart';
import 'package:mindtwin_ai/features/mood_tracking/presentation/screens/mood_checkin_screen.dart';
import 'package:mindtwin_ai/features/mindy_chat/domain/chat_message_model.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';
import 'package:mindtwin_ai/features/wearable/domain/ble_device_model.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/repositories/garden_repository.dart';
import 'package:mindtwin_ai/repositories/insights_repository.dart';
import 'package:mindtwin_ai/repositories/wearable_repository.dart';
import 'package:mindtwin_ai/services/ai/gemini_ai_service.dart';
import 'package:mindtwin_ai/services/api/api_client.dart';
import 'package:mindtwin_ai/services/export/report_export_service.dart';
import 'package:mindtwin_ai/services/notifications/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotificationBridge implements NotificationBridge {
  bool permitted;
  final List<int> scheduledIds = [];
  final List<int> cancelledIds = [];
  bool cancelledAll = false;
  int shownNowCount = 0;

  _FakeNotificationBridge({this.permitted = true});

  @override
  Future<bool> initializeChannel() async => true;

  @override
  Future<bool> hasNotificationPermission() async => permitted;

  @override
  Future<bool> requestNotificationPermission() async => permitted;

  @override
  Future<bool> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    scheduledIds.add(id);
    return true;
  }

  @override
  Future<bool> cancelReminder(int id) async {
    cancelledIds.add(id);
    return true;
  }

  @override
  Future<bool> cancelAllReminders(List<int> ids) async {
    cancelledAll = true;
    cancelledIds.addAll(ids);
    return true;
  }

  @override
  Future<bool> showNow({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!permitted) return false;
    shownNowCount++;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NotificationService.resetBridge();
  });

  group('MoodEntry Stress Level & Serialization', () {
    test('MoodEntry preserves optional stressLevel through Map roundtrip', () {
      final entry = MoodEntry(
        id: 'm_stress_1',
        userId: 'u_1',
        mood: 'Stressed',
        intensity: 8,
        stressLevel: 7,
        notes: 'Deadline crunch',
        emotionTags: const ['Tense'],
        timestamp: DateTime(2026, 12, 4, 15, 30),
      );

      final restored = MoodEntry.fromMap(entry.toMap());
      expect(restored.stressLevel, 7);
      expect(restored.intensity, 8);
      expect(restored.mood, 'Stressed');

      // Missing stressLevel remains null
      final legacyMap = entry.toMap()..remove('stressLevel');
      expect(MoodEntry.fromMap(legacyMap).stressLevel, isNull);
    });
  });

  group('Demo Mode Isolation for Wearable Telemetry', () {
    test('WearableController with demoMode=false starts disconnected with null reading', () {
      final repo = WearableRepository();
      final controller = WearableController(repo, 'real_uid_1', isDemoMode: false);

      expect(controller.state.isDemoActive, false);
      expect(controller.state.isConnected, false);
      expect(controller.state.latestReading, isNull);
      controller.dispose();
    });

    test('WearableController with demoMode=true provides simulated preview and disconnect clears device', () async {
      final repo = WearableRepository();
      final controller = WearableController(repo, 'demo_user_001', isDemoMode: true);

      expect(controller.state.isDemoActive, true);
      expect(controller.state.latestReading?.isSimulated, true);

      const demoDevice = BleDeviceInfo(
        id: 'DEMO:ESP32:MINDTWIN:01',
        name: 'MindTwin ESP32 Band (Demo)',
        rssi: -50,
      );
      await controller.connect(demoDevice);
      expect(controller.state.isConnected, true);
      expect(controller.state.connectedDevice?.id, demoDevice.id);

      await controller.disconnect();
      expect(controller.state.isConnected, false);
      expect(controller.state.connectedDevice, isNull);
      controller.dispose();
    });
  });

  group('Notification Service Scheduling & Permissions', () {
    test('Permission denial leaves notifications disabled without faking success', () async {
      final bridge = _FakeNotificationBridge(permitted: false);
      NotificationService.setBridgeForTesting(bridge);

      final res = await NotificationService.setNotificationsEnabled(true);
      expect(res.success, false);
      expect(res.permissionDenied, true);
      expect(await NotificationService.areNotificationsEnabled(), false);
      expect(bridge.scheduledIds, isEmpty);
    });

    test('Enabling and toggling individual reminders schedules and cancels accurately', () async {
      final bridge = _FakeNotificationBridge(permitted: true);
      NotificationService.setBridgeForTesting(bridge);

      final res = await NotificationService.setNotificationsEnabled(true);
      expect(res.success, true);
      expect(await NotificationService.areNotificationsEnabled(), true);
      expect(bridge.scheduledIds, containsAll([1001, 1002]));
      expect(bridge.cancelledIds, contains(1003)); // disabled by default

      await NotificationService.setReminderEnabled('mindful_break', false);
      expect(bridge.cancelledIds, contains(1002));

      final testRes = await NotificationService.sendTestNotification();
      expect(testRes.success, true);
      expect(bridge.shownNowCount, 1);

      await NotificationService.setNotificationsEnabled(false);
      expect(bridge.cancelledAll, true);
    });
  });

  group('Mindy AI Context Injection & Honest Fallback Labels', () {
    test('ChatMessage handles Tamil (தமிழ்) greeting cleanly', () {
      final tamilMsgs = ChatMessage.initialGreeting('Ananya', 'Tamil (தமிழ்)');
      expect(tamilMsgs.first.text, contains('வணக்கம் Ananya'));
    });
  });

  group('Mindy Context + Insights Honesty + PDF Export', () {
    test('ChatMessage source labels distinguish Live AI vs Offline Fallback cleanly', () {
      final liveMsg = ChatMessage(
        id: 'c1',
        text: 'Hello',
        isUser: false,
        timestamp: DateTime(2026, 12, 4),
        provider: 'fastapi-groq',
      );
      expect(liveMsg.isFallback, false);
      expect(liveMsg.sourceLabel, 'Live AI');

      final fallbackMsg = ChatMessage(
        id: 'c2',
        text: 'Offline',
        isUser: false,
        timestamp: DateTime(2026, 12, 4),
        provider: 'offline-fallback',
      );
      expect(fallbackMsg.isFallback, true);
      expect(fallbackMsg.sourceLabel, 'Offline Fallback');
    });

    test('GeminiAiService includes recent_mood, recent_stress, and activities_count in FastAPI payload', () async {
      Map<String, dynamic>? body;
      final mockClient = MockClient((req) async {
        body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'reply': 'I noticed your stress is 7/10 today.',
            'provider': 'groq',
            'crisis_support': false,
          }),
          200,
        );
      });

      final ai = GeminiAiService(
        client: mockClient,
        apiClient: ApiClient(client: mockClient),
      );

      final res = await ai.generateDetailedMindyResponse(
        userMessage: 'Help me unwind',
        language: 'English',
        userName: 'Alex',
        recentVitals: {'mood': 'Stressed', 'stressLevel': 7, 'activitiesCount': 3},
      );

      expect(body?['recent_mood'], 'Stressed');
      expect(body?['recent_stress'], 7);
      expect(body?['activities_count'], 3);
      expect(res.provider, 'fastapi-groq');
    });

    test('InsightsRepository returns zero metrics (no fabricated telemetry) for fresh user', () async {
      final repo = InsightsRepository();
      final report = await repo.getReportForUser('brand_new_uid_001', 'Weekly');

      expect(report.averageHeartRate, 0);
      expect(report.hrTrendData, isEmpty);
      expect(report.dominantMood, 'No entries yet');
    });

    test('ReportExportService generates real PDF 1.4 bytes and writes valid file', () async {
      final tempDir = await Directory.systemTemp.createTemp('mindtwin_pdf_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final report = WellnessReportModel.demoReport('Weekly');
      final twin = DigitalTwinModel.demoModel('u_export');
      final garden = DigitalGardenState.defaultState(ownerUid: 'u_export');

      final exported = await ReportExportService.exportReportToPdf(
        report,
        twin: twin,
        garden: garden,
        userName: 'Test User',
        directoryOverride: tempDir,
      );

      final file = File(exported.filePath);
      expect(await file.exists(), true);
      expect(exported.byteCount, greaterThan(400));

      final rawBytes = await file.readAsBytes();
      final asciiHead = ascii.decode(rawBytes.take(8).toList());
      expect(asciiHead, '%PDF-1.4');
      final fullText = ascii.decode(rawBytes);
      expect(fullText, contains('%%EOF'));
      expect(fullText, contains('MindTwin AI - Weekly Wellness Report'));
    });
  });

  group('Activities Practice Type Labels & Interactive Input Gating', () {
    test('All 14 activities report valid interactive (11) vs guided (3) labels', () {
      expect(activityCatalog.length, 14);
      final interactive =
          activityCatalog.where((a) => a.isInteractiveModule).toList();
      final guided =
          activityCatalog.where((a) => !a.isInteractiveModule).toList();
      expect(interactive.length, 11);
      expect(guided.length, 3);
    });

    testWidgets('ReflectiveJournalingWidget requires user reflection text before saving', (tester) async {
      bool completed = false;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ReflectiveJournalingWidget(
                  onFinish: (_) => completed = true,
                ),
              ),
            ),
          ),
        ),
      );

      // Button disabled initially before writing anything
      ElevatedButton button = tester.widget(find.byKey(const Key('journal_save_btn')));
      expect(button.onPressed, isNull);

      // Enter text -> button unlocks and triggers onFinish
      await tester.enterText(
        find.byKey(const Key('journal_content_input')),
        'Warm morning sunlight eased my mind today.',
      );
      await tester.pump();
      button = tester.widget(find.byKey(const Key('journal_save_btn')));
      expect(button.onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('journal_save_btn')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump();
      expect(completed, true);
    });
  });

  group('3D Digital Garden Engine & Camera Ray Picking', () {
    test('GardenCamera3D projects 3D coordinates and intersects ground ray within normalized sanctuary bounds', () {
      const camera = GardenCamera3D();
      const viewport = Size(360, 420);

      final centerProj = camera.project(const Vec3(0, 0, 0), viewport);
      expect(centerProj, isNotNull);
      expect(centerProj!.offset.dx, inInclusiveRange(0, viewport.width));
      expect(centerProj.offset.dy, inInclusiveRange(0, viewport.height));

      final hitPct = camera.screenToGardenPercent(
        const Offset(180, 230),
        viewport,
      );
      expect(hitPct, isNotNull);
      expect(hitPct!.dx, inInclusiveRange(8.0, 92.0));
      expect(hitPct.dy, inInclusiveRange(12.0, 88.0));

      expect(
        GardenTerrainMath.heightAt(2.15, 1.95),
        lessThan(GardenTerrainMath.heightAt(-3.0, -3.0)),
      );
    });

    testWidgets('Garden3DSceneWidget renders orbit/zoom controls cleanly without layout errors', (tester) async {
      final state = DigitalGardenState.defaultState(ownerUid: 'u_3d_test');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Garden3DSceneWidget(
              gardenState: state,
              richnessLevel: 3,
              onSelectPlant: (_) {},
              onSelectDecoration: (_) {},
              onPlaceObject: (_, __) {},
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Drag to Pan • Pinch & Twist to Zoom/Rotate'), findsOneWidget);
      expect(find.byTooltip('Zoom In'), findsOneWidget);
      expect(find.byTooltip('Zoom Out'), findsOneWidget);
      expect(find.byTooltip('Reset 3D Angle'), findsOneWidget);

      await tester.tap(find.byTooltip('Zoom In'));
      await tester.pump();
      await tester.tap(find.byTooltip('Reset 3D Angle'));
      await tester.pump();
    });
  });

  group('Mini-Games Difficulty, Stats, Healthy Policy & Mindy Context', () {
    test('HealthyRewardPolicy enforces daily XP cap without blocking free play', () {
      final now = DateTime.now();
      final records = List.generate(
        HealthyRewardPolicy.dailyRewardedSessionCap,
        (i) => ActivityCompletionRecord(
          id: 'rec_$i',
          activityId: 'memory-match',
          activityTitle: 'Memory Match',
          completedAt: now,
          durationSeconds: 45,
          contextSnapshot: {
            'score': 70 + i * 4,
            'difficulty': i == 2 ? 'deepFocus' : 'gentle',
          },
        ),
      );

      expect(HealthyRewardPolicy.xpForNewCompletion(records.take(5).toList()),
          HealthyRewardPolicy.baseSessionXP);
      expect(HealthyRewardPolicy.isDailyCapReached(records), true);
      expect(HealthyRewardPolicy.xpForNewCompletion(records), 0);

      final stats = ActivityGameStats.fromRecords('memory-match', records);
      expect(stats.sessionsPlayed, 6);
      expect(stats.bestScore, 90);
      expect(stats.highestDifficulty, 'Deep Focus');
    });

    testWidgets('MemoryMatchWidget scales pair counts by difficulty', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MemoryMatchWidget(
                difficulty: GameDifficulty.balanced,
                onFinish: (_) {},
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.textContaining('0/6 Pairs'), findsOneWidget);
      expect(find.text('Memory Match • Balanced'), findsOneWidget);
    });

    testWidgets('GentleFocusGameWidget & FocusAndMeditationWidget interactive sections work cleanly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  GentleFocusGameWidget(
                    difficulty: GameDifficulty.gentle,
                    onFinish: (_) {},
                  ),
                  const SizedBox(height: 16),
                  FocusAndMeditationWidget(
                    difficulty: GameDifficulty.balanced,
                    initialSection: FocusMeditationSection.focusReset,
                    onFinish: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.textContaining('Lv 1/5'), findsOneWidget);
      expect(find.textContaining('Focus Prep & Distraction Reset'), findsOneWidget);
    });

    test('GeminiAiService forwards enriched activity, twin and garden context safely', () async {
      Map<String, dynamic>? captured;
      final mockClient = MockClient((req) async {
        captured = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'reply': 'Great focus in Memory Match today!', 'provider': 'gemini'}),
          200,
        );
      });

      final ai = GeminiAiService(
        client: mockClient,
        apiClient: ApiClient(client: mockClient),
      );

      final res = await ai.generateDetailedMindyResponse(
        userMessage: 'How did my wellness go?',
        language: 'English',
        userName: 'Sam',
        recentVitals: {
          'mood': 'Calm',
          'activitiesCount': 4,
          'recentActivity': 'Memory Match',
          'twinWellbeing': 82,
          'gardenXP': 120,
        },
      );

      expect(captured?['recent_activity'], 'Memory Match');
      expect(captured?['wellbeing_score'], 82);
      expect(captured?['garden_xp'], 120);
      expect(res.provider, 'fastapi-gemini');
    });
  });

  group('UI Fixes, Edit Mode Persistence & Overflow Regression Tests', () {
    test('GardenPlant & DigitalGardenState persist rotation, scale, variety and intentional deletion', () {
      final plant = GardenPlant(
        id: 'p_edit',
        type: PlantType.tree,
        name: 'Japanese Maple',
        variety: 'Japanese Maple',
        x: 34,
        y: 62,
        rotation: 135,
        scale: 1.4,
        growthStage: 3,
        stageProgress: 100,
        waterCount: 4,
        plantedAt: DateTime(2026, 12, 1),
      );
      final baseState = DigitalGardenState.defaultState(ownerUid: 'u_edit');
      final edited = baseState.copyWith(
        plants: [plant],
        decorations: const [],
      );

      final restored = DigitalGardenState.fromMap(
        edited.toMap(),
        fallbackOwner: 'u_edit',
      );
      expect(restored.plants.length, 1);
      expect(restored.plants.first.variety, 'Japanese Maple');
      expect(restored.plants.first.rotation, 135);
      expect(restored.plants.first.scale, 1.4);
      expect(restored.decorations, isEmpty);
    });

    testWidgets('MoodCheckinScreen removes Intensity Level and retains Stress Level & tags', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: MoodCheckinScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Intensity Level'), findsNothing);
      expect(find.text('Stress Level'), findsOneWidget);
      expect(find.text('Emotion Tags (Optional)'), findsOneWidget);
      expect(find.text('Save Mood Entry'), findsOneWidget);
    });

    testWidgets('ReportSummaryCard fits narrow 300px width without RenderFlex overflow', (tester) async {
      const report = WellnessReportModel(
        id: 'rep_weekly_narrow',
        type: 'Weekly',
        dateRange: 'Today (18 check-ins & practices)',
        averageHeartRate: 71.5,
        averageSpo2: 98.4,
        averageEda: 2.35,
        dominantMood: 'Calm',
        averageMoodIntensity: 7,
        totalSteps: 6420,
        recommendations: [],
        hrTrendData: [70, 72, 71],
        moodTrendData: [7, 8, 7],
        activityTrendData: [4500, 6200, 5800],
        moodCheckInsCount: 12,
        activitiesCompletedCount: 6,
        gardenXP: 145,
        gardenPlantsCount: 4,
        hasLiveSensors: true,
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: SingleChildScrollView(
                  child: ReportSummaryCard(report: report),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Weekly Wellness Summary'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('DigitalGardenScreen opens exclusively in 3D with Edit Mode & zero 2D toggle', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: DigitalGardenScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Eco 2D'), findsNothing);
      expect(find.text('3D Digital Garden'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Plant'), findsOneWidget);
      expect(find.text('Decorate'), findsOneWidget);

      await tester.tap(find.text('Edit'));
      await tester.pump();
      expect(find.text('Garden Edit Mode'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    test('Garden3DRenderer.findClosestObjectAt selects lantern, bench, and tree accurately', () {
      final now = DateTime(2026, 12, 5, 10);
      final state = DigitalGardenState(
        ownerUid: 'hit_test_user',
        plants: [
          GardenPlant(
            id: 'plant-tree-1',
            type: PlantType.tree,
            name: 'Cypress Pine',
            x: 22,
            y: 34,
            growthStage: 3,
            stageProgress: 100,
            waterCount: 4,
            plantedAt: now,
          ),
        ],
        decorations: [
          GardenDecoration(
            id: 'decor-lantern-1',
            type: DecorationType.lantern,
            name: 'Stone Lantern',
            x: 24,
            y: 66,
            placedAt: now,
          ),
          GardenDecoration(
            id: 'decor-bench-1',
            type: DecorationType.bench,
            name: 'Cedar Bench',
            x: 78,
            y: 42,
            placedAt: now,
          ),
        ],
      );

      const camera = GardenCamera3D();
      const size = Size(400, 320);

      for (final target in [
        (id: 'decor-lantern-1', kind: 'decor', x: 24.0, y: 66.0, dy: 0.25),
        (id: 'decor-bench-1', kind: 'decor', x: 78.0, y: 42.0, dy: 0.20),
        (id: 'plant-tree-1', kind: 'plant', x: 22.0, y: 34.0, dy: 0.35),
      ]) {
        final anchor = GardenCamera3D.gardenPercentToWorld(target.x, target.y);
        final bodyProj = camera.project(
          Vec3(anchor.x, anchor.y + target.dy, anchor.z),
          size,
        );
        expect(bodyProj, isNotNull);

        final hit = Garden3DRenderer.findClosestObjectAt(
          tap: bodyProj!.offset,
          size: size,
          camera: camera,
          state: state,
        );
        expect(hit, isNotNull, reason: 'Expected ${target.id} to be hit');
        expect(hit!.id, target.id);
        expect(hit.kind, target.kind);
      }

      // Clamped screen-to-garden projection still yields valid in-bounds coordinates
      final picked = camera.screenToGardenPercent(const Offset(200, 60), size);
      expect(picked, isNotNull);
      expect(picked!.dx, inInclusiveRange(8.0, 92.0));
      expect(picked.dy, inInclusiveRange(12.0, 88.0));
    });

    test('GardenTerrainMath.clampPlantPosition constrains plants inside bounds and outside pond', () {
      final topLeft = GardenTerrainMath.clampPlantPosition(-15, 2);
      expect(topLeft.dx, inInclusiveRange(8.0, 92.0));
      expect(topLeft.dy, inInclusiveRange(12.0, 88.0));

      final bottomRight = GardenTerrainMath.clampPlantPosition(110, 98);
      expect(bottomRight.dx, inInclusiveRange(8.0, 92.0));
      expect(bottomRight.dy, inInclusiveRange(12.0, 88.0));

      int testedPondSamples = 0;
      for (double x = 20; x <= 90; x += 2) {
        for (double y = 20; y <= 88; y += 2) {
          final w = GardenCamera3D.gardenPercentToWorld(x, y);
          if (GardenTerrainMath.isInsidePond(w.x, w.z)) {
            testedPondSamples++;
            final clamped = GardenTerrainMath.clampPlantPosition(x, y);
            expect(clamped.dx, inInclusiveRange(8.0, 92.0));
            expect(clamped.dy, inInclusiveRange(12.0, 88.0));
            final clampedWorld = GardenCamera3D.gardenPercentToWorld(clamped.dx, clamped.dy);
            expect(
              GardenTerrainMath.isInsidePond(clampedWorld.x, clampedWorld.z),
              isFalse,
              reason: 'Pond point ($x, $y) was not pushed to dry rim ($clamped)',
            );
          }
        }
      }
      expect(testedPondSamples, greaterThan(0));
    });

    test('GardenRepository transform updates and removals persist across reload', () async {
      SharedPreferences.setMockInitialValues({});
      const uid = 'persist_garden_user';
      final repo = GardenRepository();

      var state = await repo.placeDecoration(
        uid,
        DecorationType.lantern,
        30,
        62,
        rotation: 15,
        scale: 1.0,
      );
      final lantern = state.decorations.lastWhere(
        (d) => d.type == DecorationType.lantern,
      );

      state = await repo.plantSeed(
        uid,
        PlantType.sunflower,
        42,
        54,
        variety: 'Sunbeam',
      );
      final sunflower = state.plants.lastWhere(
        (p) => p.type == PlantType.sunflower && p.variety == 'Sunbeam',
      );

      await repo.updateDecorationTransform(
        uid,
        lantern.id,
        x: 38,
        y: 68,
        rotation: 120,
        scale: 1.35,
      );
      await repo.updatePlantTransform(
        uid,
        sunflower.id,
        x: 28,
        y: 44,
        rotation: 90,
        scale: 1.25,
      );

      final reloadedRepo = GardenRepository();
      final reloaded = await reloadedRepo.getGardenState(uid);
      final savedLantern = reloaded.decorations.firstWhere((d) => d.id == lantern.id);
      expect(savedLantern.x, 38);
      expect(savedLantern.y, 68);
      expect(savedLantern.rotation, 120);
      expect(savedLantern.scale, 1.35);

      final savedSunflower = reloaded.plants.firstWhere((p) => p.id == sunflower.id);
      expect(savedSunflower.x, 28);
      expect(savedSunflower.y, 44);
      expect(savedSunflower.rotation, 90);
      expect(savedSunflower.scale, 1.25);

      await reloadedRepo.removeDecoration(uid, lantern.id);
      await reloadedRepo.removePlant(uid, sunflower.id);

      final afterDelete = await GardenRepository().getGardenState(uid);
      expect(afterDelete.decorations.any((d) => d.id == lantern.id), isFalse);
      expect(afterDelete.plants.any((p) => p.id == sunflower.id), isFalse);
    });

    testWidgets('DigitalGardenScreen selecting object shows Delete & persists removal on confirm', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: DigitalGardenScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final sceneFinder = find.byType(Garden3DSceneWidget);
      expect(sceneFinder, findsOneWidget);
      final sceneRect = tester.getRect(sceneFinder);

      final defaultState = DigitalGardenState.defaultState(ownerUid: 'default_user');
      final targetPlant = defaultState.plants.first;
      final proj = const GardenCamera3D().project(
        GardenCamera3D.gardenPercentToWorld(targetPlant.x, targetPlant.y),
        sceneRect.size,
      );
      expect(proj, isNotNull);

      await tester.tapAt(sceneRect.topLeft + proj!.offset);
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Deselect'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      await tester.ensureVisible(find.text('Delete'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Delete'));
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Remove Object?'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Remove Object?'), findsNothing);
      expect(find.text('Deselect'), findsNothing);

      final persisted = await GardenRepository().getGardenState('default_user');
      expect(persisted.plants.any((p) => p.id == targetPlant.id), isFalse);
    });

    test('Garden object taxonomy maps all placeable categories and identities cleanly', () {
      expect(gardenPlaceableCatalog.length, 23);
      final coveredCategories = gardenPlaceableCatalog.map((e) => e.category).toSet();
      expect(coveredCategories, containsAll(GardenObjectCategory.values));

      for (final entry in gardenPlaceableCatalog) {
        expect(entry.name, isNotEmpty);
        expect(entry.emoji, isNotEmpty);
        expect(entry.subtitle, isNotEmpty);
        expect(entry.isPlant ? entry.plantType : entry.decorationType, isNotNull);
        final parsed = catalogEntryFromPlacementToken(entry.placementToken);
        expect(parsed?.key, entry.key);
      }

      final cypress = GardenPlant(
        id: 't_cypress',
        type: PlantType.tree,
        name: 'Whispering Cypress',
        variety: 'Whispering Cypress',
        x: 30,
        y: 30,
        growthStage: 2,
        stageProgress: 50,
        waterCount: 1,
        plantedAt: DateTime(2026, 12, 5),
      );
      expect(identifyPlant(cypress).emoji, '🌲');
      expect(identifyPlant(cypress).category, GardenObjectCategory.trees);

      final bush = GardenDecoration(
        id: 't_bush',
        type: DecorationType.shrub,
        name: 'Flowering Hydrangea Bush',
        x: 60,
        y: 60,
        placedAt: DateTime(2026, 12, 5),
      );
      expect(identifyDecoration(bush).emoji, '🌿');
      expect(identifyDecoration(bush).category, GardenObjectCategory.decor);

      // Strict Plant vs Decorate filtering checks (zero cross-leakage)
      final plantsOnly = catalogEntriesForMode(isPlantMode: true);
      final decorOnly = catalogEntriesForMode(isPlantMode: false);
      expect(plantsOnly.length, 15);
      expect(decorOnly.length, 8);
      expect(plantsOnly.every((e) => e.isPlant && plantModeCategories.contains(e.category)), isTrue);
      expect(decorOnly.every((e) => !e.isPlant && decorateModeCategories.contains(e.category)), isTrue);
    });

    testWidgets('Strict Plant vs Decorate filtering, staged Place/Cancel & Garden Legend work cleanly', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: DigitalGardenScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Verify Labels toggle on 3D viewport works cleanly
      expect(find.text('Labels'), findsOneWidget);
      await tester.tap(find.text('Labels'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Labels On'), findsOneWidget);

      // Open Plant mode -> must show ONLY plant categories and ZERO decorative items
      await tester.ensureVisible(find.text('Plant'));
      await tester.tap(find.text('Plant'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Plant Catalog'), findsOneWidget);
      expect(find.text('Decorate Catalog'), findsNothing);
      expect(find.text('🌱 All Plants'), findsOneWidget);
      expect(find.text('🌳 Trees'), findsAtLeastNWidgets(1));
      expect(find.text('🌸 Flowers'), findsAtLeastNWidgets(1));
      expect(find.text('🪴 Plants'), findsAtLeastNWidgets(1));
      expect(find.text('💡 Lighting'), findsNothing);
      expect(find.text('🪨 Decor'), findsNothing);
      expect(find.text('💧 Water'), findsNothing);
      expect(find.text('🏮 Stone Lantern'), findsNothing);
      expect(find.text('🪑 Garden Bench'), findsNothing);

      // Switch directly to Decorate mode -> closes Plant Catalog & shows ONLY decorations
      await tester.ensureVisible(find.text('Decorate'));
      await tester.tap(find.text('Decorate'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Plant Catalog'), findsNothing);
      expect(find.text('Decorate Catalog'), findsOneWidget);
      expect(find.text('🏡 All Decor'), findsOneWidget);
      expect(find.text('💡 Lighting'), findsAtLeastNWidgets(1));
      expect(find.text('🪨 Decor'), findsAtLeastNWidgets(1));
      expect(find.text('💧 Water'), findsAtLeastNWidgets(1));
      expect(find.text('🌳 Trees'), findsNothing);
      expect(find.text('🌸 Flowers'), findsNothing);
      expect(find.text('🪴 Plants'), findsNothing);
      expect(find.text('🌸 Cherry Blossom'), findsNothing);
      expect(find.text('🌻 Golden Sunflower'), findsNothing);

      // Stage Stone Lantern from Lighting tab (does not commit yet)
      await tester.ensureVisible(find.text('💡 Lighting').first);
      await tester.tap(find.text('💡 Lighting').first);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.ensureVisible(find.text('Add Selected'));
      await tester.tap(find.text('Add Selected'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Decorate Catalog'), findsNothing);
      expect(find.text('🏮 Placing Stone Lantern'), findsOneWidget);
      expect(find.text('Place'), findsOneWidget);

      var repoState = await GardenRepository().getGardenState('default_user');
      expect(repoState.decorations.length, 2); // still starter count before Place

      // Confirm Place -> adds exactly 1 lantern and selects it with emoji identity
      await tester.ensureVisible(find.text('Place'));
      await tester.tap(find.text('Place'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('🏮 Placing Stone Lantern'), findsNothing);
      repoState = await GardenRepository().getGardenState('default_user');
      expect(repoState.decorations.length, 3);
      expect(find.text('🏮 Stone Lantern'), findsOneWidget);

      // Stage Cherry Blossom from Plant mode and Cancel without adding anything
      await tester.ensureVisible(find.text('Deselect'));
      await tester.tap(find.text('Deselect'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.ensureVisible(find.text('Plant'));
      await tester.tap(find.text('Plant'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.ensureVisible(find.text('🌳 Trees').first);
      await tester.tap(find.text('🌳 Trees').first);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.ensureVisible(find.text('Add Selected'));
      await tester.tap(find.text('Add Selected'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('🌸 Placing Cherry Blossom'), findsOneWidget);
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('🌸 Placing Cherry Blossom'), findsNothing);

      // Open Garden Object Legend & tap grouped Stone Lantern × 2 entry to select
      await tester.ensureVisible(find.text('Legend'));
      await tester.tap(find.text('Legend'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.textContaining('Garden Object Legend (6)'), findsOneWidget);
      expect(find.text('Stone Lantern × 2'), findsOneWidget);

      await tester.ensureVisible(find.text('Stone Lantern × 2'));
      await tester.tap(find.text('Stone Lantern × 2'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('🏮 Stone Lantern'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Decorate panel closes via re-tap, Close X button, outside tap, Back & Edit mode switch', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: DigitalGardenScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // 1) Toggle open & close by clicking Decorate twice
      await tester.ensureVisible(find.text('Decorate'));
      await tester.tap(find.text('Decorate'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsOneWidget);

      await tester.tap(find.text('Decorate'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsNothing);

      // 2) Close via explicit Close / X button
      await tester.tap(find.text('Decorate'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsOneWidget);
      await tester.ensureVisible(find.text('Close'));
      await tester.tap(find.text('Close'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsNothing);

      // 3) Dismiss via tapping outside the panel (top XP pill area)
      await tester.ensureVisible(find.text('Decorate'));
      await tester.tap(find.text('Decorate'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsOneWidget);
      await tester.ensureVisible(find.text('0 XP'));
      await tester.tap(find.text('0 XP'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsNothing);

      // 4) Dismiss via Android Back button before leaving DigitalGardenScreen
      await tester.ensureVisible(find.text('Decorate'));
      await tester.tap(find.text('Decorate'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsNothing);
      expect(find.byType(DigitalGardenScreen), findsOneWidget);

      // 5) Switch Decorate -> Edit -> + Decor -> + Plant / Tree -> Cancel without getting stuck
      await tester.ensureVisible(find.text('Decorate'));
      await tester.tap(find.text('Decorate'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Edit'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsNothing);
      expect(find.text('Garden Edit Mode'), findsOneWidget);

      await tester.ensureVisible(find.text('+ Decor'));
      await tester.tap(find.text('+ Decor'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsOneWidget);

      await tester.ensureVisible(find.text('+ Plant / Tree'));
      await tester.tap(find.text('+ Plant / Tree'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Decorate Catalog'), findsNothing);
      expect(find.text('Plant Catalog'), findsOneWidget);

      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Plant Catalog'), findsNothing);
      expect(find.text('Garden Edit Mode'), findsNothing);
      expect(find.text('Decorate'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
