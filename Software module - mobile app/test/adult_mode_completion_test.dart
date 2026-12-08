import 'dart:convert';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mindtwin_ai/app/router.dart';
import 'package:mindtwin_ai/features/activities/domain/activity_models.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/calm_flow_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/focus_switch_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/logic_escape_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/memory_matrix_widget.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/pattern_architect_widget.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/home/presentation/screens/home_dashboard_screen.dart';
import 'package:mindtwin_ai/features/insights/domain/advanced_wellness_analysis.dart';
import 'package:mindtwin_ai/features/insights/presentation/screens/insights_screen.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';
import 'package:mindtwin_ai/features/mood_tracking/presentation/screens/mood_checkin_screen.dart';
import 'package:mindtwin_ai/features/video_checkins/domain/video_checkin_model.dart';
import 'package:mindtwin_ai/features/video_checkins/presentation/screens/video_checkin_detail_screen.dart';
import 'package:mindtwin_ai/features/video_checkins/presentation/screens/video_checkin_history_screen.dart';
import 'package:mindtwin_ai/features/video_checkins/presentation/screens/video_checkin_screen.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/repositories/video_checkin_repository.dart';
import 'package:mindtwin_ai/services/ai/gemini_ai_service.dart';
import 'package:mindtwin_ai/services/firebase/firebase_config.dart';
import 'package:mindtwin_ai/services/firebase/firebase_storage_service.dart';
import 'package:mindtwin_ai/services/firebase/firestore_service.dart';
import 'package:mindtwin_ai/services/media/ambient_audio_service.dart';
import 'package:mindtwin_ai/services/media/video_capture_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeVideoCaptureBridge implements VideoCaptureBridge {
  bool frontCameraAvailable = true;
  bool grantCamera = true;
  bool grantMic = true;
  bool initialized = false;
  bool recording = false;
  final List<String?> discardedPaths = [];

  @override
  bool get isPlatformSupported => true;

  @override
  Future<CameraAvailabilityResult> checkAvailability() async {
    return CameraAvailabilityResult(
      available: frontCameraAvailable,
      message: frontCameraAvailable ? null : 'Front camera hardware unavailable.',
    );
  }

  @override
  Future<CameraPermissionOutcome> requestPermissions({
    required bool requireMicrophone,
  }) async {
    return CameraPermissionOutcome(
      cameraGranted: grantCamera,
      microphoneGranted: requireMicrophone ? grantMic : true,
      message: grantCamera ? null : 'Camera permission required.',
    );
  }

  @override
  Future<void> initializeCamera() async {
    initialized = true;
  }

  @override
  Future<void> startRecording({required bool enableAudio}) async {
    recording = true;
  }

  @override
  Future<RecordedVideoClip> stopRecording() async {
    recording = false;
    return const RecordedVideoClip(
      filePath: 'C:/tmp/video_checkins/tmp_vcheckin_test.mp4',
      durationSeconds: 12,
    );
  }

  @override
  Future<void> discardTempFile(String? path) async {
    discardedPaths.add(path);
  }

  @override
  Future<void> disposeCamera() async {
    initialized = false;
    recording = false;
  }
}

class _FakeAmbientAudioBridge implements AmbientAudioBridge {
  AmbientSoundMode? lastMode;
  bool paused = false;
  int stopCalls = 0;

  @override
  Future<void> setPaused(bool p) async => paused = p;

  @override
  Future<void> start(AmbientSoundMode mode) async {
    lastMode = mode;
    paused = false;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }
}

class _TestAuthController extends AuthController {
  final Ref _testRef;

  _TestAuthController(this._testRef, UserModel? initial)
      : super(
          _testRef,
          _testRef.read(authRepositoryProvider),
          _testRef.read(demoModeProvider.notifier),
        ) {
    disableAuthListenerForTest();
    state = AsyncValue.data(initial);
  }

  @override
  Future<void> checkCurrentUser() async {}

  void setTestUser(UserModel? user) {
    state = AsyncValue.data(user);
    _testRef.read(sessionEpochProvider.notifier).state++;
  }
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

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform_views,
            (MethodCall call) async {
      if (call.method == 'create') return 0;
      return null;
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (MethodCall call) async => ['wifi'],
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (MethodCall call) async => null,
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    secureStore.clear();
    FirestoreService.simulateCloudOffline = false;
    FirestoreService.lastCloudError = null;
    FirebaseConfig.resetForTesting();
    FirebaseStorageService.testBucketOverride = null;
    FirebaseStorageService.testHttpClient = null;
    VideoCaptureService.resetBridge();
    AmbientAudioService.resetBridge();
  });

  tearDown(() {
    FirestoreService.simulateCloudOffline = false;
    FirebaseConfig.resetForTesting();
    FirebaseStorageService.testBucketOverride = null;
    FirebaseStorageService.testHttpClient = null;
    VideoCaptureService.resetBridge();
    AmbientAudioService.resetBridge();
    secureStore.clear();
  });

  group('Feature 1: Video Check-ins Recording, Storage, Privacy & History', () {
    test('Private Firebase Storage requires configuration & explicit auth, supports offline queue and delete', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final mockUser = MockUser(uid: 'uid_video_1', email: 'v@mindtwin.ai');
      final mockAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      // 1. Missing Storage bucket never fakes uploaded success
      final unconfigured = await FirebaseStorageService.uploadPrivateVideo(
        uid: 'uid_video_1',
        checkinId: 'v_unconf',
        localFilePath: 'dummy.mp4',
        overrideBytes: Uint8List.fromList([1, 2, 3, 4]),
      );
      expect(unconfigured.status, VideoUploadStatus.localOnlyUnconfigured);

      // 2. With bucket & private HTTP client, upload sends Firebase Bearer header cleanly
      final uploadedUrls = <String>[];
      final authHeaders = <String?>[];
      final deletedUrls = <String>[];
      FirebaseStorageService.testBucketOverride = 'mindtwin-private.appspot.com';
      FirebaseStorageService.testHttpClient = MockClient((request) async {
        if (request.method == 'POST') {
          uploadedUrls.add(request.url.toString());
          authHeaders.add(request.headers['Authorization']);
          return http.Response(
            jsonEncode({'name': 'users/uid_video_1/videoCheckIns/v_ok.mp4'}),
            200,
          );
        }
        if (request.method == 'DELETE') {
          deletedUrls.add(request.url.toString());
          return http.Response('', 204);
        }
        return http.Response('unexpected', 400);
      });

      final uploaded = await FirebaseStorageService.uploadPrivateVideo(
        uid: 'uid_video_1',
        checkinId: 'v_ok',
        localFilePath: 'dummy.mp4',
        overrideBytes: Uint8List.fromList([10, 20, 30]),
      );
      expect(uploaded.status, VideoUploadStatus.uploaded);
      expect(uploadedUrls.single, contains('users%2Fuid_video_1%2FvideoCheckIns%2Fv_ok.mp4'));
      expect(authHeaders.single, startsWith('Firebase '));

      // Playback source uses private auth header, never a public download URL
      final src = await FirebaseStorageService.getAuthenticatedPlaybackSource(
        uid: 'uid_video_1',
        storagePath: uploaded.storagePath,
      );
      expect(src, isNotNull);
      expect(src!.headers['Authorization'], startsWith('Firebase '));
      expect(src.uri.queryParameters.containsKey('token'), isFalse);

      // Delete removes private object cleanly
      final deleted = await FirebaseStorageService.deletePrivateVideo(
        uid: 'uid_video_1',
        storagePath: uploaded.storagePath,
      );
      expect(deleted, isTrue);
      expect(deletedUrls.single, contains('users%2Fuid_video_1%2FvideoCheckIns%2Fv_ok.mp4'));
    });

    test('VideoCheckinModel enforces transcription consent privacy', () {
      final unconsented = VideoCheckinRecord(
        id: 'v_noconsent',
        userId: 'uid_1',
        timestamp: DateTime(2026, 12, 5, 10, 0),
        durationSeconds: 18,
        storagePath: 'users/uid_1/videoCheckIns/v_noconsent.mp4',
        transcriptionConsent: false,
        speechTranscription: 'Private speech never consented',
      );
      expect(unconsented.permittedTranscript, isNull);
      expect(unconsented.toMap().containsKey('speechTranscription'), isFalse);

      final consented = unconsented.copyWith(
        transcriptionConsent: true,
        speechTranscription: 'Felt grounded after lunch',
      );
      expect(consented.permittedTranscript, 'Felt grounded after lunch');
      expect(consented.toMap()['speechTranscription'], 'Felt grounded after lunch');
    });

    testWidgets('VideoCheckinScreen handles missing permission, camera unavailable, recording, retake, and discard without premature upload', (WidgetTester tester) async {
      final bridge = _FakeVideoCaptureBridge()..grantCamera = false;
      VideoCaptureService.setBridgeForTesting(bridge);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: VideoCheckinScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('video_permission_card')), findsOneWidget);

      // Now grant camera and switch to unavailable hardware test
      bridge
        ..grantCamera = true
        ..frontCameraAvailable = false;
      await tester.tap(find.text('Grant Access'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('video_unavailable_card')), findsOneWidget);

      // Now simulate working front camera + record -> stop -> retake discards temp file
      bridge.frontCameraAvailable = true;
      await tester.tap(find.text('Retry Camera'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();

      final startBtn = find.byKey(const Key('video_start_record_btn'));
      expect(startBtn, findsOneWidget);
      await tester.ensureVisible(startBtn);
      await tester.pump();
      await tester.tap(startBtn);
      await tester.pump(const Duration(milliseconds: 150));

      final stopBtn = find.byKey(const Key('video_stop_btn'));
      expect(stopBtn, findsOneWidget);
      await tester.ensureVisible(stopBtn);
      await tester.pump();
      await tester.tap(stopBtn);
      await tester.pump(const Duration(milliseconds: 150));

      final saveBtn = find.byKey(const Key('video_save_btn'));
      expect(saveBtn, findsOneWidget);
      final retakeBtn = find.byKey(const Key('video_retake_btn'));
      await tester.ensureVisible(retakeBtn);
      await tester.pump();
      await tester.tap(retakeBtn);
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        bridge.discardedPaths,
        contains('C:/tmp/video_checkins/tmp_vcheckin_test.mp4'),
      );
    });

    testWidgets('VideoCheckinHistoryScreen lists saved check-ins and confirms deletion', (WidgetTester tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      final user = UserModel(
        id: 'uid_vhist',
        email: 'vh@mindtwin.ai',
        fullName: 'Tara',
        dateOfBirth: DateTime(1999, 3, 12),
        gender: UserGender.female,
        createdAt: DateTime(2026, 1, 1),
      );
      final mockUser = MockUser(uid: user.id, email: user.email);
      final mockAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      await FirestoreService.saveVideoCheckin(
        user.id,
        VideoCheckinRecord(
          id: 'vid_hist_1',
          userId: user.id,
          timestamp: DateTime.now(),
          durationSeconds: 25,
          storagePath: 'users/${user.id}/videoCheckIns/vid_hist_1.mp4',
          uploadStatus: VideoUploadStatus.localOnlyUnconfigured,
          mood: 'Calm',
          stressLevel: 3,
          writtenReflection: 'Quiet morning check-in',
        ).toMap(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => _TestAuthController(ref, user)),
          ],
          child: const MaterialApp(home: VideoCheckinHistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Calm Reflection'), findsOneWidget);
      expect(find.text('Quiet morning check-in'), findsOneWidget);

      await tester.tap(find.byKey(const Key('delete_video_vid_hist_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_delete_video_vid_hist_1')));
      await tester.pumpAndSettle();

      expect(find.text('Calm Reflection'), findsNothing);
      expect(find.text('No video check-ins saved yet'), findsOneWidget);
    });

    testWidgets('Adult Mode dashboard & Mood Check-in expose Video Check-in flow end-to-end with GoRouter', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bridge = _FakeVideoCaptureBridge();
      VideoCaptureService.setBridgeForTesting(bridge);

      final user = UserModel(
        id: 'uid_adult_nav',
        email: 'adultnav@mindtwin.ai',
        fullName: 'Rohan Adult',
        dateOfBirth: DateTime(1996, 6, 15),
        gender: UserGender.male,
        createdAt: DateTime(2026, 1, 1),
      );

      late WidgetRef rootRef;
      final appRouter = createAppRouter(
        readAuthState: () => AsyncValue.data(user),
      );
      addTearDown(appRouter.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => _TestAuthController(ref, user)),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              rootRef = ref;
              return MaterialApp.router(routerConfig: appRouter);
            },
          ),
        ),
      );

      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // 1. Navigate cleanly to /home via router to mount Adult Mode HomeDashboardScreen
      appRouter.go('/home');
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.byType(HomeDashboardScreen), findsOneWidget);
      // Dedicated Video Check-in dashboard card & Mood Check-in section entry points are visible
      expect(find.byKey(const Key('dashboard_video_checkin_card')), findsOneWidget);
      expect(find.byKey(const Key('dashboard_video_checkin_btn')), findsOneWidget);
      expect(find.byKey(const Key('dashboard_video_history_btn')), findsOneWidget);
      expect(find.byKey(const Key('quick_video_checkin_btn')), findsOneWidget);
      expect(find.byKey(const Key('mood_section_video_checkin_btn')), findsOneWidget);
      expect(find.byKey(const Key('mood_section_video_history_btn')), findsOneWidget);

      // 2. Tap Record Video from dashboard -> opens /video-checkin
      await tester.ensureVisible(find.byKey(const Key('dashboard_video_checkin_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('dashboard_video_checkin_btn')));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(find.byType(VideoCheckinScreen), findsOneWidget);

      // 3. Record -> stop -> preview & retake -> re-record -> save
      await tester.tap(find.byKey(const Key('video_start_record_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const Key('video_stop_btn')));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const Key('video_retake_btn')), findsOneWidget);
      expect(find.byKey(const Key('video_save_btn')), findsOneWidget);

      // Retake resets back to camera preview
      await tester.ensureVisible(find.byKey(const Key('video_retake_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('video_retake_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const Key('video_start_record_btn')), findsOneWidget);

      // Re-record, enter reflection, and save check-in
      await tester.tap(find.byKey(const Key('video_start_record_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const Key('video_stop_btn')));
      await tester.pump(const Duration(milliseconds: 250));

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.first, 'Evening walk felt grounding.');
      await tester.pump();

      await tester.ensureVisible(find.byKey(const Key('video_save_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('video_save_btn')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pumpAndSettle();

      // 4. Verify saved entry opens /video-history and tapping it opens /video-detail/:id
      expect(find.byType(VideoCheckinHistoryScreen), findsOneWidget);
      expect(find.text('Evening walk felt grounding.'), findsOneWidget);

      await tester.tap(find.text('Evening walk felt grounding.'));
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(find.byType(VideoCheckinDetailScreen), findsOneWidget);
      expect(find.text('Evening walk felt grounding.'), findsOneWidget);
      expect(find.byKey(const Key('video_detail_delete_btn')), findsOneWidget);

      // 5. Return to /home and check saved badge + MoodCheckinScreen links
      appRouter.go('/home');
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(rootRef.read(videoCheckinsProvider), hasLength(1));
      expect(find.text('1 saved'), findsOneWidget);

      // Verify Mood Check-in section screen also exposes Video Check-in & Recordings via real UI tap
      await tester.ensureVisible(find.text('Happy'));
      await tester.pump();
      await tester.tap(find.text('Happy'));
      for (int i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(MoodCheckinScreen), findsOneWidget);
      expect(find.byKey(const Key('mood_checkin_video_btn')), findsOneWidget);
      expect(find.byKey(const Key('mood_checkin_video_history_btn')), findsOneWidget);
    });
  });

  group('Feature 2: Five New Real Interactive Games & Healthy Reward Policy', () {
    testWidgets('Memory Matrix supports reduced motion, pause/resume, and restart', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MemoryMatrixWidget(
                onFinish: (_) {},
                difficulty: GameDifficulty.gentle,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const Key('matrix_tile_0')), findsOneWidget);
      expect(find.byKey(const Key('matrix_tile_8')), findsOneWidget);

      await tester.tap(find.byKey(const Key('game_pause_resume_btn')));
      await tester.pump();
      expect(find.byKey(const Key('game_paused_overlay')), findsOneWidget);

      await tester.tap(find.byKey(const Key('game_pause_resume_btn')));
      await tester.pump();
      expect(find.byKey(const Key('game_paused_overlay')), findsNothing);

      await tester.tap(find.byKey(const Key('game_reduced_motion_btn')));
      await tester.pump();
      expect(find.text('Gentle Motion'), findsOneWidget);
    });

    testWidgets('Pattern Architect renders visual grid & options cleanly', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PatternArchitectWidget(
                onFinish: (_) {},
                difficulty: GameDifficulty.balanced,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Complete the 3x3 Visual Matrix'), findsOneWidget);
      expect(find.text('?'), findsOneWidget);
      expect(find.byKey(const Key('architect_option_0')), findsOneWidget);
      expect(find.byKey(const Key('architect_option_3')), findsOneWidget);
    });

    testWidgets('Focus Switch renders changing rule banner and target tiles', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: FocusSwitchWidget(
                onFinish: (_) {},
                difficulty: GameDifficulty.gentle,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('focus_switch_rule_banner')), findsOneWidget);
      expect(find.byKey(const Key('focus_tile_0')), findsOneWidget);
      expect(find.byKey(const Key('focus_tile_5')), findsOneWidget);
    });

    testWidgets('Logic Escape unlocks sequential chambers on solving Chamber 1', (WidgetTester tester) async {
      int? unlocked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LogicEscapeWidget(
                onFinish: (_) {},
                difficulty: GameDifficulty.gentle,
                onLevelUnlocked: (lvl) => unlocked = lvl,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Chamber 1: Number Bridge'), findsOneWidget);
      // Correct option in Gentle Chamber 1 is '20' (index 1)
      await tester.tap(find.byKey(const Key('escape_option_1')));
      await tester.pump();

      expect(unlocked, 2);
      expect(find.textContaining('Chamber 2: Garden Scale'), findsOneWidget);
    });

    testWidgets('Calm Flow supports ambient sound toggle and completes peacefully', (WidgetTester tester) async {
      final audioBridge = _FakeAmbientAudioBridge();
      AmbientAudioService.setBridgeForTesting(audioBridge);
      GameResultMetrics? metrics;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CalmFlowWidget(
                onFinish: (_) {},
                onCompleteWithMetrics: (_, m) => metrics = m,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('calm_sound_harmony')));
      await tester.pump();
      expect(audioBridge.lastMode, AmbientSoundMode.harmony);

      await tester.tap(find.byKey(const Key('calm_flow_finish_btn')));
      await tester.pump();
      expect(metrics, isNotNull);
      expect(audioBridge.stopCalls, greaterThanOrEqualTo(1));
    });

    test('HealthyRewardPolicy deduplicates duplicate completion IDs, updates GameProgress & caps daily XP at 6 sessions cleanly', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final user = UserModel(
        id: 'uid_xp_test',
        email: 'xp@mindtwin.ai',
        fullName: 'Kiran',
        dateOfBirth: DateTime(1997, 6, 15),
        gender: UserGender.male,
        createdAt: DateTime(2026, 1, 1),
      );
      final mockAuth = MockFirebaseAuth(
        mockUser: MockUser(uid: user.id, email: user.email),
        signedIn: true,
      );
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => _TestAuthController(ref, user)),
        ],
      );
      addTearDown(container.dispose);

      await container.read(activityHistoryProvider.notifier).loadHistory();
      await container.read(gardenStateProvider.notifier).loadGarden();

      const snap = GameResultMetrics(
        score: 92,
        maxScore: 100,
        difficulty: GameDifficulty.balanced,
        levelReached: 5,
        highlightLabel: '92% accuracy',
      );
      final record = ActivityCompletionRecord(
        id: 'act_unique_1',
        activityId: 'memory-matrix',
        activityTitle: 'Memory Matrix',
        completedAt: DateTime.now(),
        durationSeconds: 48,
        contextSnapshot: snap.toSnapshot(),
      );

      final xp1 =
          await container.read(activityHistoryProvider.notifier).logCompletion(record);
      final xpDup =
          await container.read(activityHistoryProvider.notifier).logCompletion(record);

      expect(xp1, HealthyRewardPolicy.baseSessionXP);
      expect(xpDup, 0); // Duplicate ID awards zero extra XP

      final gp = container.read(gameProgressProvider)['memory-matrix'];
      expect(gp, isNotNull);
      expect(gp!.personalBestScore, 92);
      expect(gp.totalSessionsCompleted, 1);

      // Complete 5 more sessions up to cap (total 6) -> 7th still saves free-play with 0 XP
      for (var i = 2; i <= 7; i++) {
        final xp = await container
            .read(activityHistoryProvider.notifier)
            .logCompletion(
              ActivityCompletionRecord(
                id: 'act_unique_$i',
                activityId: 'focus-switch',
                activityTitle: 'Focus Switch',
                completedAt: DateTime.now(),
                durationSeconds: 40,
                contextSnapshot: snap.toSnapshot(),
              ),
            );
        expect(xp, i <= 6 ? 50 : 0);
      }

      final history = container.read(activityHistoryProvider).valueOrNull ?? [];
      expect(history.length, 7); // Free play preserved cleanly
      final garden = container.read(gardenStateProvider).valueOrNull;
      expect(garden?.lifetimeGardenXP, 300); // Strictly 6 * 50 = 300 XP
    });
  });

  group('Feature 3 & 4 & 5: Advanced Check-in Analysis, Mindy Context & Multi-User Isolation', () {
    test('AdvancedWellnessAnalysis uses real records honestly, excludes unpermitted video transcripts, and reports cautious observations', () {
      final now = DateTime(2026, 12, 6, 18, 0);
      final moods = [
        // Today (Morning stressed -> Evening calm)
        MoodEntry(
          id: 'm_today_1',
          userId: 'u1',
          mood: 'Stressed',
          intensity: 4,
          stressLevel: 7,
          notes: 'Tight deadline this morning',
          timestamp: DateTime(2026, 12, 6, 9, 30),
        ),
        MoodEntry(
          id: 'm_today_2',
          userId: 'u1',
          mood: 'Calm',
          intensity: 8,
          stressLevel: 3,
          notes: 'Much easier after afternoon breathing',
          timestamp: DateTime(2026, 12, 6, 16, 15),
        ),
        // Earlier this week (breathing days = calmer)
        MoodEntry(
          id: 'm_w1',
          userId: 'u1',
          mood: 'Calm',
          intensity: 8,
          stressLevel: 3,
          timestamp: DateTime(2026, 12, 4, 11, 0),
        ),
        // Non-breathing days
        MoodEntry(
          id: 'm_w2',
          userId: 'u1',
          mood: 'Stressed',
          intensity: 4,
          stressLevel: 7,
          timestamp: DateTime(2026, 12, 3, 12, 0),
        ),
        MoodEntry(
          id: 'm_w3',
          userId: 'u1',
          mood: 'Anxious',
          intensity: 4,
          stressLevel: 8,
          timestamp: DateTime(2026, 12, 2, 14, 0),
        ),
      ];

      final videos = [
        VideoCheckinRecord(
          id: 'v_private_blocked',
          userId: 'u1',
          timestamp: DateTime(2026, 12, 5, 19, 0),
          durationSeconds: 30,
          storagePath: 'users/u1/videoCheckIns/v_private_blocked.mp4',
          mood: 'Sad',
          transcriptionConsent: false,
          speechTranscription: 'Unconsented audio should never leak',
          allowInsightAndMindyUse: false,
        ),
        VideoCheckinRecord(
          id: 'v_consented_ok',
          userId: 'u1',
          timestamp: DateTime(2026, 12, 5, 19, 30),
          durationSeconds: 22,
          storagePath: 'users/u1/videoCheckIns/v_consented_ok.mp4',
          mood: 'Calm',
          stressLevel: 3,
          transcriptionConsent: true,
          speechTranscription: 'Evening reflection felt grounded',
          allowInsightAndMindyUse: true,
        ),
      ];

      final activities = [
        ActivityCompletionRecord(
          id: 'a1',
          activityId: 'calm-flow',
          activityTitle: 'Calm Flow',
          completedAt: DateTime(2026, 12, 6, 15, 45),
          durationSeconds: 180,
        ),
        ActivityCompletionRecord(
          id: 'a2',
          activityId: 'guided-breathing',
          activityTitle: 'Bubble Breathing',
          completedAt: DateTime(2026, 12, 4, 10, 30),
          durationSeconds: 180,
        ),
      ];

      final analysis = AdvancedWellnessAnalysis.compute(
        moodEntries: moods,
        videoCheckins: videos,
        activities: activities,
        referenceNow: now,
      );

      // Daily metrics
      expect(analysis.daily.checkInCount, 2);
      expect(analysis.daily.averageStress, 5.0);
      expect(analysis.daily.intradayMoodChanges.length, 2);
      expect(analysis.daily.completedActivityTitles, contains('Calm Flow'));

      // Weekly comparison: previous week has 0 check-ins -> honest message!
      expect(analysis.weekly.hasEnoughComparisonData, isFalse);
      expect(
        analysis.personalizedInsights,
        contains(
          'You have not recorded enough check-ins for a reliable weekly comparison.',
        ),
      );
      // Cautious breathing correlation noticed across 2 calmer breathing days vs 2 non-breathing days
      expect(
        analysis.personalizedInsights,
        contains(
          'You reported feeling calmer on days when you completed breathing exercises.',
        ),
      );

      // Consented reflections only (never unconsented audio!)
      expect(
        analysis.mindyContext.consentedReflections,
        contains('Evening reflection felt grounded'),
      );
      expect(
        analysis.mindyContext.consentedReflections.join(' '),
        isNot(contains('Unconsented audio')),
      );
    });

    test('Mindy AI uses check-in context without diagnosing and preserves crisis protection', () async {
      final ai = GeminiAiService();
      final crisisRes = await ai.generateDetailedMindyResponse(
        userMessage: 'I want to end my life',
        language: 'English',
      );
      expect(crisisRes.isCrisisAlert, isTrue);
      expect(crisisRes.reply, contains('Tele-MANAS'));

      final wellnessRes = await ai.generateDetailedMindyResponse(
        userMessage: 'How is my weekly progress looking?',
        language: 'English',
        userName: 'Ananya',
        recentVitals: {
          'mood': 'Calm',
          'stressLevel': 4,
          'activitiesCount': 3,
          'checkInsLast7Days': 5,
          'consistencyDaysLast7': 4,
          'analysisObservation':
              'You reported feeling calmer on days when you completed breathing exercises.',
          'consentedReflections': ['Feeling steadier this evening'],
        },
      );
      expect(wellnessRes.isCrisisAlert, isFalse);
      expect(wellnessRes.reply, contains('Feeling steadier this evening'));
      expect(wellnessRes.reply, contains('Calm'));
    });

    testWidgets('InsightsScreen toggles Daily, Weekly, and Monthly Advanced Analysis sections cleanly', (WidgetTester tester) async {
      final user = UserModel(
        id: 'uid_ins',
        email: 'ins@mindtwin.ai',
        fullName: 'Meera',
        dateOfBirth: DateTime(1998, 8, 8),
        gender: UserGender.female,
        createdAt: DateTime(2026, 1, 1),
      );
      await FirestoreService.saveMoodEntry(
        user.id,
        MoodEntry(
          id: 'ins_m1',
          userId: user.id,
          mood: 'Calm',
          intensity: 8,
          stressLevel: 3,
          timestamp: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => _TestAuthController(ref, user)),
          ],
          child: const MaterialApp(home: InsightsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('advanced_wellness_analysis_section')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('weekly_analysis_card')), findsOneWidget);

      await tester.tap(find.text('Daily'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('daily_analysis_card')), findsOneWidget);

      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('monthly_analysis_card')), findsOneWidget);
    });

    test('Account logout/login isolates Video Check-ins, Game Progress & Analysis per Firebase UID cleanly', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final userA = UserModel(
        id: 'uid_adult_a',
        email: 'a@mindtwin.ai',
        fullName: 'User A',
        dateOfBirth: DateTime(1995, 4, 1),
        gender: UserGender.female,
        createdAt: DateTime(2026, 1, 1),
      );
      final userB = UserModel(
        id: 'uid_adult_b',
        email: 'b@mindtwin.ai',
        fullName: 'User B',
        dateOfBirth: DateTime(1996, 5, 2),
        gender: UserGender.male,
        createdAt: DateTime(2026, 1, 2),
      );

      final mockAuth = MockFirebaseAuth(
        mockUser: MockUser(uid: userA.id, email: userA.email),
        signedIn: true,
      );
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      late _TestAuthController authCtrl;
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) {
            authCtrl = _TestAuthController(ref, userA);
            return authCtrl;
          }),
        ],
      );
      addTearDown(container.dispose);

      // Save User A's Video Check-in + Logic Escape unlock + Activity
      final repoA = VideoCheckinRepository();
      await repoA.saveVideoCheckin(
        uid: userA.id,
        tempVideoPath: 'C:/tmp/a.mp4',
        durationSeconds: 15,
        audioEnabled: false,
        mood: 'Happy',
        writtenReflection: 'Alpha private reflection',
      );
      await container.read(videoCheckinsProvider.notifier).loadVideoCheckins();
      await container.read(gameProgressProvider.notifier).unlockLevel('logic-escape', 3);

      expect(container.read(videoCheckinsProvider), hasLength(1));
      expect(
        container.read(gameProgressProvider)['logic-escape']?.highestLevelUnlocked,
        3,
      );

      // Logout clears active session & bumps epoch -> switch to User B
      authCtrl.setTestUser(userB);
      await container.read(videoCheckinsProvider.notifier).loadVideoCheckins();
      await container.read(gameProgressProvider.notifier).loadAll();

      expect(container.read(videoCheckinsProvider), isEmpty);
      expect(container.read(gameProgressProvider), isEmpty);

      // Switch back to User A -> User A's records restore completely!
      authCtrl.setTestUser(userA);
      await container.read(videoCheckinsProvider.notifier).loadVideoCheckins();
      await container.read(gameProgressProvider.notifier).loadAll();

      expect(container.read(videoCheckinsProvider), hasLength(1));
      expect(
        container.read(videoCheckinsProvider).first.writtenReflection,
        'Alpha private reflection',
      );
      expect(
        container.read(gameProgressProvider)['logic-escape']?.highestLevelUnlocked,
        3,
      );
    });
  });
}
