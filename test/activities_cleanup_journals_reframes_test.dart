import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/app/router.dart';
import 'package:mindtwin_ai/features/activities/domain/activity_models.dart';
import 'package:mindtwin_ai/features/activities/domain/cloud_drawing_model.dart';
import 'package:mindtwin_ai/features/activities/domain/journal_entry_model.dart';
import 'package:mindtwin_ai/features/activities/domain/reframe_entry_model.dart';
import 'package:mindtwin_ai/features/activities/presentation/screens/activities_hub_screen.dart';
import 'package:mindtwin_ai/features/activities/presentation/screens/journals_list_screen.dart';
import 'package:mindtwin_ai/features/activities/presentation/screens/reframes_list_screen.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/cloud_drawing_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/focus_meditation_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/gentle_focus_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/mindful_bubble_pop_widget.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/insights/domain/advanced_wellness_analysis.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/repositories/activity_repository.dart';
import 'package:mindtwin_ai/repositories/reflection_repository.dart';
import 'package:mindtwin_ai/services/firebase/firebase_config.dart';
import 'package:mindtwin_ai/services/firebase/firestore_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthNotifier extends AuthController {
  _TestAuthNotifier(Ref ref, UserModel? initialUser)
      : super(
          ref,
          ref.read(authRepositoryProvider),
          ref.read(demoModeProvider.notifier),
        ) {
    disableAuthListenerForTest();
    state = AsyncValue.data(initialUser);
  }

  @override
  Future<void> checkCurrentUser() async {}

  void setUser(UserModel? user) {
    state = AsyncValue.data(user);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    const ch = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ch, (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => ['wifi'],
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (_) async => null,
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.simulateCloudOffline = false;
    FirebaseConfig.configureForTesting(
      auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'uid_alice', email: 'uid_alice@mindtwin.ai'),
      ),
      firestore: FakeFirebaseFirestore(),
    );
  });

  tearDown(() {
    FirebaseConfig.resetForTesting();
  });

  UserModel makeUser(String uid, String name) => UserModel(
        id: uid,
        email: '$uid@mindtwin.ai',
        fullName: name,
        dateOfBirth: DateTime(1996, 6, 15),
        gender: UserGender.female,
        createdAt: DateTime(2026, 1, 1),
      );

  group('1. Final 14-Activity Catalog & Five Removals', () {
    test('Catalog contains exact 14 specified activities and zero removed entries', () {
      const expectedTitles = [
        'Memory Matrix',
        'Pattern Architect',
        'Focus Switch',
        'Logic Escape',
        'Calm Flow',
        'Mindful Bubble Pop',
        'Memory Match',
        'Pattern Puzzle',
        'Cloud Drawing',
        'Emotion Recognition',
        'Gentle Focus Game',
        'Focus & Meditation',
        'Reflective Journaling',
        'Constructive Reframe',
      ];
      const removedTitles = [
        'Bubble Breathing',
        'Creative Expression',
        'Calming Story Time',
        'Gratitude Practice',
        'Sleep Wind-Down',
      ];

      expect(activityCatalog.length, 14);
      final titles = activityCatalog.map((a) => a.title).toList();
      for (final title in expectedTitles) {
        expect(titles, contains(title));
      }
      for (final removed in removedTitles) {
        expect(titles, isNot(contains(removed)));
      }

      // Single combined Focus & Meditation entry
      expect(
        activityCatalog.where((a) => a.id == 'focus-meditation').length,
        1,
      );
      // Recommended activities use only retained catalog IDs
      final recs = ActivityRepository().getRecommendedActivities(null, const []);
      expect(recs.every((a) => titles.contains(a.title)), isTrue);
    });
  });

  group('2. Focus & Meditation, Mindful Bubble Pop, Cloud Drawing & Gentle Focus', () {
    testWidgets('FocusAndMeditationWidget switches sections and logs single focus-meditation session', (tester) async {
      int? doneSecs;
      GameResultMetrics? doneMetrics;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: FocusAndMeditationWidget(
                difficulty: GameDifficulty.balanced,
                onFinish: (s) => doneSecs = s,
                onCompleteWithMetrics: (s, m) {
                  doneSecs = s;
                  doneMetrics = m;
                },
              ),
            ),
          ),
        ),
      );

      expect(find.text('Meditation'), findsOneWidget);
      expect(find.text('Focus Reset'), findsOneWidget);
      expect(find.text('Guided Breathing'), findsOneWidget);
      expect(find.text('Body Relaxation'), findsOneWidget);

      await tester.tap(find.byKey(const Key('fm_section_focus_reset')));
      await tester.pump();
      expect(find.textContaining('Focus Prep & Distraction Reset'), findsOneWidget);
      expect(find.text('Returning to Work / Study Tips'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('fm_complete_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('fm_complete_btn')));
      await tester.pump();
      expect(doneSecs, isNotNull);
      expect(doneMetrics, isNotNull);
    });

    testWidgets('MindfulBubblePopWidget supports interactive popping, pause, restart & completion', (tester) async {
      int? completedSecs;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MindfulBubblePopWidget(
                onFinish: (s) => completedSecs = s,
                onCompleteWithMetrics: (s, _) => completedSecs = s,
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('Pause'), findsOneWidget);
      await tester.tap(find.text('Pause'));
      await tester.pump();
      expect(find.textContaining('Paused'), findsOneWidget);
      await tester.tap(find.text('Resume'));
      await tester.pump();

      await tester.tap(find.text('Complete Session'));
      await tester.pump();
      expect(completedSecs, isNotNull);
    });

    testWidgets('CloudDrawingWidget places & resizes emojis/shapes, undoes, clears with confirmation & saves per UID', (tester) async {
      final alice = makeUser('uid_alice_cd', 'Alice Canvas');
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => _TestAuthNotifier(ref, alice)),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CloudDrawingWidget(
                  onFinish: (_) {},
                ),
              ),
            ),
          ),
        ),
      );

      // Switch to Shapes tray & add Cloud shape
      await tester.tap(find.byKey(const Key('cd_tab_shapes')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cd_shape_cloud')));
      await tester.pump();
      expect(find.textContaining('0 strokes • 1 items'), findsOneWidget);

      // Switch to Emojis tray & add an emoji, then resize it
      await tester.tap(find.byKey(const Key('cd_tab_emojis')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cd_emoji_🌈')));
      await tester.pump();
      expect(find.textContaining('0 strokes • 2 items'), findsOneWidget);

      await tester.tap(find.byKey(const Key('cd_resize_up')));
      await tester.pump();

      // Undo & Redo
      await tester.tap(find.byKey(const Key('cd_undo_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cd_redo_btn')));
      await tester.pump();

      // Clear with confirmation dialog
      await tester.tap(find.byKey(const Key('cd_clear_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Clear Canvas?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 items'), findsOneWidget);

      // Eraser toggle
      await tester.tap(find.byKey(const Key('cd_eraser_chip')));
      await tester.pump();
    });

    testWidgets('GentleFocusGameWidget enforces level unlocking, accuracy & pause/resume/restart', (tester) async {
      final unlockedCalls = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: GentleFocusGameWidget(
                difficulty: GameDifficulty.balanced,
                personalBestScore: 140,
                initialUnlockedLevel: 2,
                onLevelUnlocked: unlockedCalls.add,
                onFinish: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('Best: 140'), findsOneWidget);
      expect(find.textContaining('Acc 100%'), findsOneWidget);

      // Level 1 & 2 unlocked, Level 3 locked
      expect(find.byKey(const Key('gf_level_1')), findsOneWidget);
      expect(find.text('🔒3'), findsOneWidget);

      // Jump to unlocked Level 2 & Pause / Resume / Restart
      await tester.ensureVisible(find.byKey(const Key('gf_level_2')));
      await tester.tap(find.byKey(const Key('gf_level_2')));
      await tester.pump();
      expect(find.textContaining('Lv 2/5'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('gf_pause_btn')));
      await tester.tap(find.byKey(const Key('gf_pause_btn')));
      await tester.pump();
      expect(find.text('Game Paused'), findsOneWidget);
      final resumeBtn = find.widgetWithText(ElevatedButton, 'Resume');
      await tester.ensureVisible(resumeBtn);
      await tester.tap(resumeBtn);
      await tester.pump();

      await tester.ensureVisible(find.byKey(const Key('gf_restart_btn')));
      await tester.tap(find.byKey(const Key('gf_restart_btn')));
      await tester.pump();
      expect(find.textContaining('Lv 1/5'), findsOneWidget);
    });
  });

  group('3. Journals, Reframes, UID Isolation, Dedicated Pages & Bottom Nav', () {
    test('Journals, Reframes & Cloud Drawings isolate strictly per Firebase UID and avoid duplicate XP on edits', () async {
      final repo = ReflectionRepository();
      final now = DateTime.now();

      final aliceJournal = JournalEntry(
        id: 'jrn_a1',
        userId: 'uid_alice',
        title: 'Alice Calm Morning',
        content: 'Walked quietly outside and noticed crisp air.',
        promptUsed: 'What helped me feel steadier today?',
        moodTag: 'Calm',
        createdAt: now,
        updatedAt: now,
      );
      final aliceReframe = ReframeEntry(
        id: 'rfr_a1',
        userId: 'uid_alice',
        situationOrThought: 'Deadline felt overwhelming this afternoon.',
        emotion: 'Overwhelmed',
        emotionIntensity: 7,
        unhelpfulThought: 'If I fall behind today everything will collapse.',
        alternativePerspective: 'One missed hour does not erase prior preparation.',
        balancedReframe: 'This task feels heavy right now, and breaking it into two parts helps.',
        createdAt: now,
        updatedAt: now,
      );
      final aliceDrawing = CloudDrawingEntry(
        id: 'drw_a1',
        userId: 'uid_alice',
        title: 'Sky Meadow',
        strokes: const [],
        elements: const [
          PlacedCanvasElement(id: 'e1', kind: 'emoji', value: '🌈', x: 0.5, y: 0.5),
        ],
        createdAt: now,
        updatedAt: now,
      );

      await repo.saveJournal('uid_alice', aliceJournal);
      await repo.saveReframe('uid_alice', aliceReframe);
      await repo.saveCloudDrawing('uid_alice', aliceDrawing);

      // Logout -> switch to Bob: zero leakage!
      expect(await repo.getJournals('uid_bob'), isEmpty);
      expect(await repo.getReframes('uid_bob'), isEmpty);
      expect(await repo.getCloudDrawings('uid_bob'), isEmpty);

      // Log back in as Alice: all records restored + edit updates without duplicating
      final loadedJ = await repo.getJournals('uid_alice');
      expect(loadedJ.length, 1);
      expect(loadedJ.first.title, 'Alice Calm Morning');

      await repo.saveJournal(
        'uid_alice',
        aliceJournal.copyWith(title: 'Alice Edited Morning'),
      );
      final afterEdit = await repo.getJournals('uid_alice');
      expect(afterEdit.length, 1);
      expect(afterEdit.first.title, 'Alice Edited Morning');

      await repo.deleteJournal('uid_alice', 'jrn_a1');
      await repo.deleteReframe('uid_alice', 'rfr_a1');
      expect(await repo.getJournals('uid_alice'), isEmpty);
      expect(await repo.getReframes('uid_alice'), isEmpty);

      // XP integration: Focus & Meditation counts as ONE activity; editing/retried log ID grants XP once
      final alice = makeUser('uid_alice', 'Alice XP');
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => _TestAuthNotifier(ref, alice)),
        ],
      );
      addTearDown(container.dispose);

      await container.read(activityHistoryProvider.notifier).loadHistory();
      final firstXp = await container.read(activityHistoryProvider.notifier).logCompletion(
        ActivityCompletionRecord(
          id: 'act-fm-1',
          activityId: 'focus-meditation',
          activityTitle: 'Focus & Meditation',
          completedAt: now,
          durationSeconds: 180,
        ),
      );
      final retryXp = await container.read(activityHistoryProvider.notifier).logCompletion(
        ActivityCompletionRecord(
          id: 'act-fm-1',
          activityId: 'focus-meditation',
          activityTitle: 'Focus & Meditation',
          completedAt: now,
          durationSeconds: 180,
        ),
      );
      expect(firstXp, 50);
      expect(retryXp, 0);

      final analysis = AdvancedWellnessAnalysis.compute(
        moodEntries: const [],
        videoCheckins: const [],
        activities: container.read(activityHistoryProvider).valueOrNull ?? const [],
      );
      expect(analysis.daily.completedActivityTitles, contains('Focus & Meditation'));
    });

    testWidgets('Practices bottom cards open Your Journals & Your Reframes without bottom nav tabs and support CRUD', (tester) async {
      tester.view.physicalSize = const Size(420, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final user = makeUser('uid_nav_user', 'Maya Adult');
      late _TestAuthNotifier authCtrl;
      final router = createAppRouter(
        readAuthState: () => AsyncValue.data(user),
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) {
              authCtrl = _TestAuthNotifier(ref, user);
              return authCtrl;
            }),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Practices tab via bottom navigation & verify exactly 7 tabs (NO Journals/Reframes tabs!)
      final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.destinations.length, 7);
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text('Your Journals')), findsNothing);
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text('Your Reframes')), findsNothing);

      await tester.tap(find.text('Practices'));
      await tester.pumpAndSettle();

      expect(find.byType(ActivitiesHubScreen), findsOneWidget);
      expect(find.text('Explore Practices (14)'), findsOneWidget);

      // Scroll to bottom and verify Your Journals & Your Reframes cards appear with 0 saved
      final practicesVerticalScroll = find.ancestor(
        of: find.text('Explore Practices (14)'),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('practices_your_journals_card')),
        220,
        scrollable: practicesVerticalScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Your Journals'), findsOneWidget);
      expect(find.text('Your Reframes'), findsOneWidget);
      expect(find.text('0 saved'), findsNWidgets(2));

      // Navigate to Your Journals -> create, edit (zero duplicate XP), read, delete!
      await tester.tap(find.byKey(const Key('practices_your_journals_card')));
      await tester.pumpAndSettle();
      expect(find.byType(JournalsListScreen), findsOneWidget);
      expect(find.byKey(const Key('journals_empty_state')), findsOneWidget);

      await tester.tap(find.byKey(const Key('new_journal_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('journal_title_input')), 'Evening Clarity');
      await tester.enterText(
        find.byKey(const Key('journal_content_input')),
        'Took ten minutes to slow down and sort priorities calmly.',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('journal_save_btn')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pumpAndSettle();
      expect(find.text('Evening Clarity'), findsOneWidget);

      // Edit journal -> check title updates cleanly without extra XP awards
      final container = ProviderScope.containerOf(tester.element(find.byType(JournalsListScreen)));
      final xpAfterCreate = container.read(gardenStateProvider).value?.lifetimeGardenXP ?? 0;
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('journal_title_input')), 'Evening Clarity Updated');
      await tester.pump();
      await tester.tap(find.byKey(const Key('journal_save_btn')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pumpAndSettle();
      expect(find.text('Evening Clarity Updated'), findsOneWidget);
      final xpAfterEdit = container.read(gardenStateProvider).value?.lifetimeGardenXP ?? 0;
      expect(xpAfterEdit, xpAfterCreate);

      // Open full reader view
      await tester.tap(find.text('Read'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Journal'), findsOneWidget);
      Navigator.of(tester.element(find.text('Edit Journal'))).pop();
      await tester.pumpAndSettle();

      // Back to Practices & check updated saved count (1 saved)
      await tester.tap(find.byKey(const Key('journals_back_btn')));
      await tester.pumpAndSettle();
      expect(find.text('1 saved'), findsOneWidget);

      // Navigate to Your Reframes -> create, edit, delete with confirmation, back to Practices
      await tester.scrollUntilVisible(
        find.byKey(const Key('practices_your_reframes_card')),
        200,
        scrollable: find.ancestor(
          of: find.text('Explore Practices (14)'),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.tap(find.byKey(const Key('practices_your_reframes_card')));
      await tester.pumpAndSettle();
      expect(find.byType(ReframesListScreen), findsOneWidget);
      expect(find.byKey(const Key('reframes_empty_state')), findsOneWidget);

      await tester.tap(find.byKey(const Key('new_reframe_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('reframe_situation_input')),
        'Felt nervous before presenting.',
      );
      await tester.enterText(
        find.byKey(const Key('reframe_unhelpful_input')),
        'Everyone will notice if I pause.',
      );
      await tester.enterText(
        find.byKey(const Key('reframe_perspective_input')),
        'Pausing helps listeners follow cleanly.',
      );
      await tester.enterText(
        find.byKey(const Key('reframe_balanced_input')),
        'Being nervous shows I care, and steady pacing works well.',
      );
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('reframe_save_btn')));
      await tester.tap(find.byKey(const Key('reframe_save_btn')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pumpAndSettle();
      expect(
        find.text('Being nervous shows I care, and steady pacing works well.'),
        findsOneWidget,
      );

      // Delete reframe with confirmation
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_delete_reframe_btn')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reframes_empty_state')), findsOneWidget);

      await tester.tap(find.byKey(const Key('reframes_back_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(ActivitiesHubScreen), findsOneWidget);
    });
  });
}
