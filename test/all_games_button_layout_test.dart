import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/app/theme.dart';
import 'package:mindtwin_ai/features/activities/domain/activity_models.dart';
import 'package:mindtwin_ai/features/activities/domain/reframe_entry_model.dart';
import 'package:mindtwin_ai/features/activities/presentation/screens/reframes_list_screen.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/activity_modal_sheet.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/cloud_drawing_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/focus_meditation_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/game_hud_widgets.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/gentle_focus_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/mindful_bubble_pop_widget.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/repositories/reflection_repository.dart';
import 'package:mindtwin_ai/services/firebase/firebase_config.dart';
import 'package:mindtwin_ai/services/firebase/firestore_service.dart';
import 'package:mindtwin_ai/services/media/ambient_audio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAmbientAudioBridge implements AmbientAudioBridge {
  AmbientSoundMode? lastMode;
  bool paused = false;

  @override
  Future<void> setPaused(bool p) async => paused = p;

  @override
  Future<void> start(AmbientSoundMode mode) async {
    lastMode = mode;
    paused = false;
  }

  @override
  Future<void> stop() async {}
}

class _TestAuthController extends AuthController {
  _TestAuthController(Ref testRef, UserModel? initial)
      : super(
          testRef,
          testRef.read(authRepositoryProvider),
          testRef.read(demoModeProvider.notifier),
        ) {
    disableAuthListenerForTest();
    state = AsyncValue.data(initial);
  }

  @override
  Future<void> checkCurrentUser() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Map<String, String> secureStore = {};
  const secureChannel =
      MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (MethodCall call) async {
      final args = call.arguments as Map?;
      final key = args?['key']?.toString();
      switch (call.method) {
        case 'write':
          if (key != null) secureStore[key] = args?['value']?.toString() ?? '';
          return null;
        case 'read':
          return key != null ? secureStore[key] : null;
        case 'delete':
          if (key != null) secureStore.remove(key);
          return null;
        case 'deleteAll':
          secureStore.clear();
          return null;
        default:
          return null;
      }
    });
  });

  late _FakeAmbientAudioBridge audioBridge;
  late FakeFirebaseFirestore fakeFirestore;
  late MockFirebaseAuth mockAuth;
  late UserModel testUser;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    secureStore.clear();
    FirestoreService.simulateCloudOffline = false;
    FirestoreService.lastCloudError = null;
    FirebaseConfig.resetForTesting();
    fakeFirestore = FakeFirebaseFirestore();
    const uid = 'uid_layout_tester';
    mockAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: uid, email: 'layout@mindtwin.ai'),
      signedIn: true,
    );
    FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);
    audioBridge = _FakeAmbientAudioBridge();
    AmbientAudioService.setBridgeForTesting(audioBridge);
    testUser = UserModel(
      id: uid,
      fullName: 'Layout Tester',
      email: 'layout@mindtwin.ai',
      age: 26,
      createdAt: DateTime(2026, 1, 1),
    );
  });

  tearDown(() {
    FirebaseConfig.resetForTesting();
    AmbientAudioService.resetBridge();
    secureStore.clear();
  });

  void setViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpWithProviders(
    WidgetTester tester,
    Widget child, {
    Size viewport = const Size(360, 720),
    double textScale = 1.0,
    bool darkMode = false,
  }) async {
    setViewport(tester, viewport);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) {
            return _TestAuthController(ref, testUser);
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
          builder: (context, widget) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: widget!,
          ),
          home: Scaffold(
            body: SafeArea(child: child),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void expectSingleLineText(
    WidgetTester tester,
    String label, {
    Finder? scope,
    String? reason,
  }) {
    final textFinder = scope != null
        ? find.descendant(of: scope, matching: find.text(label))
        : find.text(label);
    expect(textFinder, findsWidgets, reason: 'Expected text "$label"');
    final rp = tester.renderObject<RenderParagraph>(textFinder.first);
    final singleLine = TextPainter(
      text: rp.text,
      textDirection: rp.textDirection,
      textScaler: rp.textScaler,
      maxLines: 1,
    )..layout();
    final fitsSingleLineInParent =
        singleLine.width <= (rp.constraints.maxWidth + 0.5);
    if (fitsSingleLineInParent) {
      expect(
        rp.size.height,
        lessThanOrEqualTo(singleLine.height + 4.0),
        reason: reason ??
            'Text "$label" wrapped onto multiple lines despite fitting '
                '(width=${singleLine.width}, maxW=${rp.constraints.maxWidth}, '
                'actualH=${rp.size.height}, singleH=${singleLine.height})',
      );
    } else {
      // Even when an extra-long label in square test glyphs exceeds full slot width,
      // ensure it stays readable (<= 2 lines, never breaks short words letter-by-letter).
      expect(
        rp.size.height,
        lessThanOrEqualTo((singleLine.height * 2) + 8.0),
        reason: reason ??
            'Text "$label" broke into too many lines (actualH=${rp.size.height})',
      );
    }
  }

  /// Checks that [label] inside a button renders cleanly on ONE line whenever
  /// width permits, meets [minHeight], and stays inside [viewportWidth].
  Rect expectSingleLineButton(
    WidgetTester tester,
    String label, {
    Finder? scope,
    double minHeight = 40.0,
    double? viewportWidth,
    bool forceSingleLine = false,
  }) {
    expectSingleLineText(
      tester,
      label,
      scope: scope,
      reason: 'Button text "$label" broke into multiple lines instead of 1',
    );
    final textFinder = scope != null
        ? find.descendant(of: scope, matching: find.text(label))
        : find.text(label);
    if (forceSingleLine) {
      final rp = tester.renderObject<RenderParagraph>(textFinder.first);
      final singleLine = TextPainter(
        text: rp.text,
        textDirection: rp.textDirection,
        textScaler: rp.textScaler,
        maxLines: 1,
      )..layout();
      expect(rp.size.height, lessThanOrEqualTo(singleLine.height + 4.0),
          reason: 'Expected "$label" strictly on 1 line');
    }

    final buttonAncestor = find.ancestor(
      of: textFinder.first,
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    );
    expect(
      buttonAncestor,
      findsWidgets,
      reason: 'Expected Material button enclosing "$label"',
    );
    final rect = tester.getRect(buttonAncestor.first);
    expect(
      rect.height,
      greaterThanOrEqualTo(minHeight),
      reason: 'Button "$label" height ${rect.height} < $minHeight',
    );
    if (viewportWidth != null) {
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(viewportWidth + 0.5));
    }
    return rect;
  }

  void expectNoOverlap(List<Rect> rects, String groupName) {
    for (var i = 0; i < rects.length; i++) {
      for (var j = i + 1; j < rects.length; j++) {
        final overlap = rects[i].intersect(rects[j]);
        expect(
          overlap.isEmpty || overlap.width <= 0.1 || overlap.height <= 0.1,
          isTrue,
          reason: 'Buttons overlapped in $groupName: ${rects[i]} vs ${rects[j]}',
        );
      }
    }
  }

  group('Shared Responsive Game Buttons & Completion Banner', () {
    testWidgets(
      'GameCompletionBanner keeps Replay and Save & Finish single-line on 320px, 390px, and 1.35x textScale',
      (tester) async {
        for (final cfg in [
          (size: const Size(320, 640), scale: 1.0, expectRow: false),
          (size: const Size(540, 844), scale: 1.0, expectRow: true),
          (size: const Size(390, 844), scale: 1.35, expectRow: false),
        ]) {
          int replayCalls = 0;
          int finishCalls = 0;

          await pumpWithProviders(
            tester,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: GameCompletionBanner(
                metrics: const GameResultMetrics(
                  score: 92,
                  maxScore: 100,
                  difficulty: GameDifficulty.balanced,
                  levelReached: 4,
                  highlightLabel: 'Steady Focus',
                ),
                elapsedSeconds: 48,
                onReplay: () => replayCalls++,
                onClaimAndFinish: () => finishCalls++,
              ),
            ),
            viewport: cfg.size,
            textScale: cfg.scale,
          );

          expect(tester.takeException(), isNull);
          final replayRect = expectSingleLineButton(
            tester,
            'Replay',
            minHeight: 44,
            viewportWidth: cfg.size.width,
          );
          final finishRect = expectSingleLineButton(
            tester,
            'Save & Finish',
            minHeight: 44,
            viewportWidth: cfg.size.width,
          );
          expectNoOverlap([replayRect, finishRect],
              'GameCompletionBanner ${cfg.size.width}x${cfg.scale}');
          if (cfg.expectRow) {
            expect(replayRect.top, closeTo(finishRect.top, 2.0),
                reason: 'Expected horizontal Row when width allows');
            expect(replayRect.height, closeTo(finishRect.height, 2.0),
                reason: 'Expected equal button heights in horizontal Row');
          } else {
            expect(replayRect.width, closeTo(finishRect.width, 2.0),
                reason: 'Expected full equal widths when stacked');
          }

          await tester.tap(find.text('Replay'));
          await tester.pump();
          await tester.tap(find.text('Save & Finish'));
          await tester.pump();
          expect(replayCalls, 1);
          expect(finishCalls, 1);
        }
      },
    );

    testWidgets(
      'WellnessGameControlsBar and GamePausedNoticeCard stay single-line on 320px',
      (tester) async {
        bool paused = false;
        int restarts = 0;

        await pumpWithProviders(
          tester,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                WellnessGameControlsBar(
                  isPaused: paused,
                  reducedMotion: true,
                  personalBestScore: 95,
                  onTogglePause: () => paused = !paused,
                  onRestart: () => restarts++,
                  onToggleReducedMotion: () {},
                ),
                const SizedBox(height: 12),
                GamePausedNoticeCard(onResume: () => paused = false),
              ],
            ),
          ),
          viewport: const Size(320, 640),
        );

        expect(tester.takeException(), isNull);
        final pauseR = expectSingleLineButton(
          tester,
          'Pause',
          minHeight: 40,
          viewportWidth: 320,
        );
        final restartR = expectSingleLineButton(
          tester,
          'Restart',
          minHeight: 40,
          viewportWidth: 320,
        );
        final resumeR = expectSingleLineButton(
          tester,
          'Resume',
          minHeight: 46,
          viewportWidth: 320,
        );
        expectNoOverlap([pauseR, restartR, resumeR], 'HUD Controls 320px');

        await tester.tap(find.byKey(const Key('game_restart_btn')));
        await tester.pump();
        expect(restarts, 1);
      },
    );
  });

  group('ALL 14 Activities Modal Intro, Active Controls & Feedback Sheet', () {
    for (final width in [320.0, 390.0]) {
      testWidgets(
        'Every activity opens cleanly at ${width.toInt()}px width with single-line CTA and zero overflows',
        (tester) async {
          expect(activityCatalog.length, 14);
          for (final activity in activityCatalog) {
            await pumpWithProviders(
              tester,
              SingleChildScrollView(
                child: ActivityModalSheet(
                  key: ValueKey('modal_${activity.id}_$width'),
                  activity: activity,
                  initialStats: ActivityGameStats.fromRecords(
                    activity.id,
                    const [],
                  ),
                  isDailyXpCapReached: false,
                  onLevelUnlocked: (_) {},
                  onComplete: (_) async {},
                  onClose: () {},
                ),
              ),
              viewport: Size(width, 844),
            );

            expect(
              tester.takeException(),
              isNull,
              reason: '${activity.id} intro threw at ${width}px',
            );

            final startLabel = activity.isInteractiveModule
                ? 'Play Gentle Mode'
                : 'Start Practice';
            expectSingleLineButton(
              tester,
              startLabel,
              minHeight: 48,
              viewportWidth: width,
            );

            if (activity.isInteractiveModule) {
              for (final diff in GameDifficulty.values) {
                expectSingleLineText(
                  tester,
                  diff.label,
                  reason:
                      '${activity.id} difficulty ${diff.label} wrapped at ${width}px',
                );
              }
            }

            await tester.ensureVisible(find.text(startLabel));
            await tester.tap(find.text(startLabel));
            await tester.pump();

            expect(
              tester.takeException(),
              isNull,
              reason: '${activity.id} active game threw at ${width}px',
            );
          }
          // Unmount cleanly so active game periodic timers stop before test ends
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  });

  group('Per-Game Action Rows, Pause Overlays & Dialogs on 320px Mobile', () {
    testWidgets(
      'Pause/Resume & Restart buttons stay single-line across HUD-based games on 320px',
      (tester) async {
        final hudIds = [
          'memory-matrix',
          'pattern-architect',
          'focus-switch',
          'logic-escape',
          'calm-flow',
        ];
        for (final id in hudIds) {
          final activity = activityCatalog.firstWhere((a) => a.id == id);
          await pumpWithProviders(
            tester,
            SingleChildScrollView(
              child: ActivityModalSheet(
                key: ValueKey('hud_modal_$id'),
                activity: activity,
                initialStats: ActivityGameStats.fromRecords(id, const []),
                isDailyXpCapReached: false,
                onLevelUnlocked: (_) {},
                onComplete: (_) async {},
                onClose: () {},
              ),
            ),
            viewport: const Size(320, 760),
          );

          await tester.tap(find.text('Play Gentle Mode'));
          await tester.pump();

          final pauseR = expectSingleLineButton(tester, 'Pause',
              minHeight: 44, viewportWidth: 320, forceSingleLine: true);
          final restartR = expectSingleLineButton(tester, 'Restart',
              minHeight: 44, viewportWidth: 320, forceSingleLine: true);
          expectNoOverlap([pauseR, restartR], '$id controls');

          if (id == 'calm-flow') {
            expectSingleLineButton(tester, 'Complete Calm Session',
                minHeight: 46, viewportWidth: 320);
          } else if (id == 'logic-escape') {
            for (var i = 0; i < 4; i++) {
              final optBtn = find.byKey(Key('escape_option_$i'));
              expect(optBtn, findsOneWidget);
              expect(tester.getSize(optBtn).height, greaterThanOrEqualTo(46.0));
            }
          }

          await tester.tap(find.byKey(const Key('game_pause_resume_btn')));
          await tester.pump();
          expect(find.byKey(const Key('game_paused_overlay')), findsOneWidget);
          expectSingleLineButton(
            tester,
            'Resume',
            scope: find.byKey(const Key('game_paused_overlay')),
            minHeight: 46,
            viewportWidth: 320,
            forceSingleLine: true,
          );

          await tester.tap(find.byKey(const Key('game_pause_resume_btn')));
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'GentleFocusGameWidget action bar and pause overlay fit cleanly on 320px',
      (tester) async {
        await pumpWithProviders(
          tester,
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            child: GentleFocusGameWidget(
              onFinish: (_) {},
              difficulty: GameDifficulty.gentle,
            ),
          ),
          viewport: const Size(320, 760),
        );

        expect(tester.takeException(), isNull);
        final pR = expectSingleLineButton(tester, 'Pause',
            minHeight: 44, viewportWidth: 320);
        final rR = expectSingleLineButton(tester, 'Restart',
            minHeight: 44, viewportWidth: 320);
        final sR = expectSingleLineButton(tester, 'Save Progress & Finish',
            minHeight: 44, viewportWidth: 320);
        expectNoOverlap([pR, rR, sR], 'GentleFocus controls 320px');

        await tester.ensureVisible(find.byKey(const Key('gf_pause_btn')));
        await tester.tap(find.byKey(const Key('gf_pause_btn')));
        await tester.pump();

        expect(find.text('Game Paused'), findsOneWidget);
        expectSingleLineButton(
          tester,
          'Resume',
          minHeight: 44,
          viewportWidth: 320,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'MindfulBubblePopWidget Pause, Restart & Complete Session fit cleanly on 320px',
      (tester) async {
        await pumpWithProviders(
          tester,
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            child: MindfulBubblePopWidget(
              onFinish: (_) {},
              difficulty: GameDifficulty.gentle,
            ),
          ),
          viewport: const Size(320, 760),
        );

        expect(tester.takeException(), isNull);
        final pR = expectSingleLineButton(tester, 'Pause',
            minHeight: 44, viewportWidth: 320);
        final rR = expectSingleLineButton(tester, 'Restart',
            minHeight: 44, viewportWidth: 320);
        final cR = expectSingleLineButton(tester, 'Complete Session',
            minHeight: 44, viewportWidth: 320);
        expectNoOverlap([pR, rR, cR], 'MindfulBubblePop controls 320px');
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'MemoryMatchWidget Reset & Finish Anytime and EmotionRecognition options fit on 320px',
      (tester) async {
        final memoryMatch =
            activityCatalog.firstWhere((a) => a.id == 'memory-match');
        await pumpWithProviders(
          tester,
          SingleChildScrollView(
            child: ActivityModalSheet(
              activity: memoryMatch,
              initialStats:
                  ActivityGameStats.fromRecords('memory-match', const []),
              isDailyXpCapReached: false,
              onLevelUnlocked: (_) {},
              onComplete: (_) async {},
              onClose: () {},
            ),
          ),
          viewport: const Size(320, 760),
        );
        await tester.tap(find.text('Play Gentle Mode'));
        await tester.pump();

        final resetR = expectSingleLineButton(tester, 'Reset',
            minHeight: 44, viewportWidth: 320);
        final finishR = expectSingleLineButton(tester, 'Finish Anytime',
            minHeight: 44, viewportWidth: 320);
        expectNoOverlap([resetR, finishR], 'MemoryMatch 320px');

        // Also test transitioning to ActivityModalSheet Feedback result screen!
        await tester.ensureVisible(find.text('Finish Anytime'));
        await tester.tap(find.text('Finish Anytime'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        for (final label in ['Helpful', 'Neutral', 'Not for me']) {
          expectSingleLineText(
            tester,
            label,
            reason: 'Feedback option "$label" wrapped on 320px',
          );
        }
        expectSingleLineButton(
          tester,
          'Save Reflection & Earn +${HealthyRewardPolicy.baseSessionXP} XP',
          minHeight: 48,
          viewportWidth: 320,
        );
      },
    );

    testWidgets(
      'PatternPuzzleWidget & EmotionRecognitionWidget & FocusAndMeditationWidget fit cleanly on 320px',
      (tester) async {
        // Pattern Puzzle active buttons + result transition
        final patternPuzzle =
            activityCatalog.firstWhere((a) => a.id == 'pattern-puzzle');
        await pumpWithProviders(
          tester,
          SingleChildScrollView(
            child: ActivityModalSheet(
              key: const ValueKey('pp_modal_320'),
              activity: patternPuzzle,
              initialStats:
                  ActivityGameStats.fromRecords('pattern-puzzle', const []),
              isDailyXpCapReached: false,
              onLevelUnlocked: (_) {},
              onComplete: (_) async {},
              onClose: () {},
            ),
          ),
          viewport: const Size(320, 760),
        );
        await tester.tap(find.text('Play Gentle Mode'));
        await tester.pump();

        expectSingleLineButton(tester, 'Gentle Hint',
            minHeight: 40, viewportWidth: 320);
        expectSingleLineButton(tester, 'Finish Practice Anytime',
            minHeight: 42, viewportWidth: 320);
        await tester.tap(find.text('🔵').last);
        await tester.pump();
        expectSingleLineButton(tester, 'Next Pattern',
            minHeight: 46, viewportWidth: 320);

        // Emotion Recognition option & Next Expression
        final emotionRec =
            activityCatalog.firstWhere((a) => a.id == 'emotion-recognition');
        await pumpWithProviders(
          tester,
          SingleChildScrollView(
            child: ActivityModalSheet(
              key: const ValueKey('er_modal_320'),
              activity: emotionRec,
              initialStats: ActivityGameStats.fromRecords(
                  'emotion-recognition', const []),
              isDailyXpCapReached: false,
              onLevelUnlocked: (_) {},
              onComplete: (_) async {},
              onClose: () {},
            ),
          ),
          viewport: const Size(320, 760),
        );
        await tester.tap(find.text('Play Gentle Mode'));
        await tester.pump();
        expectSingleLineButton(tester, 'Moved & Appreciative',
            minHeight: 46, viewportWidth: 320);

        // Focus & Meditation Play & Complete
        await pumpWithProviders(
          tester,
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            child: FocusAndMeditationWidget(
              onFinish: (_) {},
            ),
          ),
          viewport: const Size(320, 760),
        );
        expect(tester.takeException(), isNull);
        expectSingleLineButton(tester, 'Complete Practice',
            minHeight: 46, viewportWidth: 320);
        await tester.tap(find.byKey(const Key('fm_section_focus_reset')));
        await tester.pump();
        expectSingleLineButton(tester, 'Start 45s',
            minHeight: 44, viewportWidth: 320, forceSingleLine: true);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'CloudDrawingWidget bottom buttons and Clear/Save dialogs keep buttons single-line on 320px',
      (tester) async {
        await pumpWithProviders(
          tester,
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            child: CloudDrawingWidget(onFinish: (_) {}),
          ),
          viewport: const Size(320, 820),
        );

        expect(tester.takeException(), isNull);
        final saveArtR = expectSingleLineButton(tester, 'Save Art',
            minHeight: 46, viewportWidth: 320);
        final completeR = expectSingleLineButton(
            tester, 'Complete & Reflect',
            minHeight: 46, viewportWidth: 320);
        expectNoOverlap([saveArtR, completeR], 'CloudDrawing footer 320px');

        // Draw a stroke inside canvas so Clear & Save dialogs become enabled
        final canvasRect =
            tester.getRect(find.byKey(const Key('cd_canvas_gesture_area')));
        await tester.dragFrom(
          canvasRect.center - const Offset(20, 10),
          const Offset(45, 25),
        );
        await tester.pump();

        // Clear Canvas confirmation AlertDialog
        await tester.ensureVisible(find.byKey(const Key('cd_clear_btn')));
        await tester.tap(find.byKey(const Key('cd_clear_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Clear Canvas?'), findsOneWidget);
        final cancelClearR = expectSingleLineButton(tester, 'Cancel',
            minHeight: 42, viewportWidth: 320);
        final confirmClearR = expectSingleLineButton(tester, 'Clear Canvas',
            minHeight: 42, viewportWidth: 320);
        expectNoOverlap([cancelClearR, confirmClearR], 'Clear Canvas Dialog');

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Save Drawing AlertDialog
        await tester
            .ensureVisible(find.byKey(const Key('cd_save_drawing_btn')));
        await tester.tap(find.byKey(const Key('cd_save_drawing_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Save Cloud Drawing'), findsOneWidget);
        final cancelSaveR = expectSingleLineButton(tester, 'Cancel',
            minHeight: 42, viewportWidth: 320);
        final confirmSaveR = expectSingleLineButton(tester, 'Save',
            minHeight: 42, viewportWidth: 320);
        expectNoOverlap([cancelSaveR, confirmSaveR], 'Save Drawing Dialog');

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'ReframesListScreen detail sheet and delete dialog keep buttons single-line on 320px',
      (tester) async {
        final repo = ReflectionRepository();
        await repo.saveReframe(
          testUser.id,
          ReframeEntry(
            id: 'rf_layout_1',
            userId: testUser.id,
            situationOrThought: 'Feeling behind before a presentation',
            emotion: 'Anxious',
            emotionIntensity: 6,
            unhelpfulThought: 'Everyone will judge one stumble.',
            alternativePerspective: 'Preparation beats perfection.',
            balancedReframe: 'I know my core points and can speak steadily.',
            createdAt: DateTime(2026, 5, 1),
            updatedAt: DateTime(2026, 5, 1),
          ),
        );

        await pumpWithProviders(
          tester,
          const ReframesListScreen(),
          viewport: const Size(320, 720),
        );
        await tester.pumpAndSettle();

        expect(
            find.text('I know my core points and can speak steadily.'),
            findsOneWidget);
        await tester
            .tap(find.text('I know my core points and can speak steadily.'));
        await tester.pumpAndSettle();

        final delR = expectSingleLineButton(
          tester,
          'Delete',
          scope: find.byType(BottomSheet),
          minHeight: 44,
          viewportWidth: 320,
        );
        final editR = expectSingleLineButton(
          tester,
          'Edit Reframe',
          scope: find.byType(BottomSheet),
          minHeight: 44,
          viewportWidth: 320,
        );
        expectNoOverlap([delR, editR], 'Reframes detail sheet 320px');

        await tester.tap(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text('Delete'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Delete Reframe?'), findsOneWidget);
        final cancelR = expectSingleLineButton(
          tester,
          'Cancel',
          scope: find.byType(AlertDialog),
          minHeight: 42,
          viewportWidth: 320,
        );
        final confirmDelR = expectSingleLineButton(
          tester,
          'Delete',
          scope: find.byType(AlertDialog),
          minHeight: 42,
          viewportWidth: 320,
        );
        expectNoOverlap([cancelR, confirmDelR], 'Delete Reframe dialog');

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );
  });
}
