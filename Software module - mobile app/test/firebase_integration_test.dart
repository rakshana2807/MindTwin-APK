import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/core/errors/failures.dart';
import 'package:mindtwin_ai/firebase_options.dart';
import 'package:mindtwin_ai/features/activities/domain/activity_models.dart';
import 'package:mindtwin_ai/features/garden/domain/garden_models.dart';
import 'package:mindtwin_ai/features/mindy_chat/domain/chat_message_model.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';
import 'package:mindtwin_ai/features/wearable/domain/ble_device_model.dart';
import 'package:mindtwin_ai/features/wearable/domain/sensor_data_model.dart';
import 'package:mindtwin_ai/repositories/activity_repository.dart';
import 'package:mindtwin_ai/repositories/digital_twin_repository.dart';
import 'package:mindtwin_ai/repositories/garden_repository.dart';
import 'package:mindtwin_ai/repositories/insights_repository.dart';
import 'package:mindtwin_ai/repositories/wearable_repository.dart';
import 'package:mindtwin_ai/services/firebase/firebase_auth_service.dart';
import 'package:mindtwin_ai/services/firebase/firebase_config.dart';
import 'package:mindtwin_ai/services/firebase/firestore_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Map<String, String> secureStore = {};
  const secureChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (MethodCall call) async {
      final args = call.arguments as Map?;
      final key = args?['key']?.toString();
      switch (call.method) {
        case 'write':
          if (key != null) {
            secureStore[key] = args?['value']?.toString() ?? '';
          }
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

  tearDown(() {
    FirestoreService.simulateCloudOffline = false;
    FirebaseConfig.resetForTesting();
    secureStore.clear();
  });

  group('Phase 2 Firebase Initialization & Auth Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      secureStore.clear();
    });

    test('FirebaseConfig.initialize degrades safely when native config is missing', () async {
      FirebaseConfig.resetForTesting();
      final initialized = await FirebaseConfig.initialize();
      expect(initialized, false);
      expect(FirebaseConfig.isFirebaseConfigured, false);
      expect(FirebaseConfig.initializationError, isNull);
    });

    test('DefaultFirebaseOptions provides valid explicit Web config for mindtwin-ai-3df38', () {
      const webOpts = DefaultFirebaseOptions.web;
      expect(webOpts.projectId, 'mindtwin-ai-3df38');
      expect(webOpts.authDomain, 'mindtwin-ai-3df38.firebaseapp.com');
      expect(webOpts.storageBucket, 'mindtwin-ai-3df38.firebasestorage.app');
      expect(webOpts.messagingSenderId, isNotEmpty);
      expect(webOpts.apiKey, isNotEmpty);
      expect(webOpts.appId, startsWith('1:432184021020:web:'));
      expect(DefaultFirebaseOptions.currentPlatformOrNull, isNull); // Dart VM uses Android platform
    });

    test('FirebaseConfig guards concurrent init calls and separates network errors from config errors', () async {
      FirebaseConfig.resetForTesting();
      final fakeFirestore = FakeFirebaseFirestore();
      final mockAuth = MockFirebaseAuth();
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      final results = await Future.wait([
        FirebaseConfig.initialize(),
        FirebaseConfig.initialize(),
      ]);
      expect(results, everyElement(isTrue));
      expect(FirebaseConfig.initializationError, isNull);

      FirebaseConfig.resetForTesting();
      FirebaseConfig.simulateNetworkInitFailure = true;
      final netResult = await FirebaseConfig.initialize();
      expect(netResult, isFalse);
      expect(FirebaseConfig.isNetworkErrorOnInit, isTrue);
      expect(FirebaseConfig.initializationErrorCode, 'network-unavailable');
      expect(FirebaseConfig.initializationError, isNotNull);

      FirebaseConfig.resetForTesting();
      FirebaseConfig.simulateInitFailure = true;
      final cfgResult = await FirebaseConfig.initialize();
      expect(cfgResult, isFalse);
      expect(FirebaseConfig.isNetworkErrorOnInit, isFalse);
      expect(FirebaseConfig.initializationErrorCode, 'firebase-init-failed');
    });

    test('FirebaseAuthService registration, login validation, password reset, logout, and persistence', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final mockAuth = MockFirebaseAuth();
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      final authService = FirebaseAuthService(firebaseAuth: mockAuth);

      // 1. Register user
      final registered = await authService.register(
        fullName: 'Priya Sharma',
        email: 'priya@mindtwin.ai',
        password: 'StrongPassword123!',
        age: 24,
        preferredLanguage: 'Tamil',
      );

      expect(registered.email, 'priya@mindtwin.ai');
      expect(registered.fullName, 'Priya Sharma');
      expect(registered.preferredLanguage, 'Tamil');
      expect(registered.isDemoMode, false);

      // Verify Cloud Firestore user profile saved without password
      final profileSnap = await fakeFirestore.collection('users').doc(registered.id).get();
      expect(profileSnap.exists, true);
      expect(profileSnap.data()?['email'], 'priya@mindtwin.ai');
      expect(profileSnap.data()?['age'], 24);
      expect(profileSnap.data()?.containsKey('password'), false);

      // 2. Logout
      await authService.logout();
      expect(await authService.getCurrentUser(), isNull);

      // 3. Login with valid password
      final loggedIn = await authService.login(
        email: 'priya@mindtwin.ai',
        password: 'StrongPassword123!',
      );
      expect(loggedIn.id, registered.id);
      expect(loggedIn.fullName, 'Priya Sharma');

      // 4. Auth state persistence on recreated service
      final freshServiceInstance = FirebaseAuthService(firebaseAuth: mockAuth);
      final persisted = await freshServiceInstance.getCurrentUser();
      expect(persisted, isNotNull);
      expect(persisted?.id, registered.id);
      expect(persisted?.email, 'priya@mindtwin.ai');

      // 5. Password reset succeeds for valid email and rejects blank
      await authService.sendPasswordReset('priya@mindtwin.ai');
      expect(
        () => authService.sendPasswordReset(''),
        throwsA(isA<AuthFailure>()),
      );
    });

    test('Local fallback enforces real salted password verification when Firebase is unconfigured', () async {
      FirebaseConfig.resetForTesting();
      final authService = FirebaseAuthService();

      final user = await authService.register(
        fullName: 'Local User',
        email: 'local@mindtwin.ai',
        password: 'MySecret99',
        age: 21,
        preferredLanguage: 'English',
      );
      await authService.logout();

      // Wrong password must fail
      expect(
        () => authService.login(email: 'local@mindtwin.ai', password: 'WrongPassword'),
        throwsA(isA<AuthFailure>()),
      );

      // Unknown email must fail
      expect(
        () => authService.login(email: 'unknown@mindtwin.ai', password: 'MySecret99'),
        throwsA(isA<AuthFailure>()),
      );

      // Correct password succeeds
      final ok = await authService.login(email: 'local@mindtwin.ai', password: 'MySecret99');
      expect(ok.id, user.id);

      // Password reset clearly reports unconfigured Firebase instead of faking success
      expect(
        () => authService.sendPasswordReset('local@mindtwin.ai'),
        throwsA(isA<AuthFailure>()),
      );
    });
  });

  group('Phase 2 Cloud Firestore CRUD, Sync, Migration & Isolation Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      secureStore.clear();
      FirestoreService.simulateCloudOffline = false;
    });

    test('All 8 domain collections read/write to Cloud Firestore without duplicates', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final mockUser = MockUser(uid: 'uid_alice', email: 'alice@mindtwin.ai', displayName: 'Alice');
      final mockAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      // 1 & 2. Mood entries (multiple check-ins same day + deduplication)
      final mood1 = MoodEntry(
        id: 'mood_1001',
        userId: 'uid_alice',
        mood: 'Calm',
        intensity: 8,
        notes: 'Morning walk',
        emotionTags: const ['Peaceful'],
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
      );
      final mood2 = MoodEntry(
        id: 'mood_1002',
        userId: 'uid_alice',
        mood: 'Happy',
        intensity: 9,
        notes: 'Great lunch',
        emotionTags: const ['Grateful'],
        timestamp: DateTime.now(),
      );
      await FirestoreService.saveMoodEntry('uid_alice', mood1);
      await FirestoreService.saveMoodEntry('uid_alice', mood1); // duplicate save
      await FirestoreService.saveMoodEntry('uid_alice', mood2);

      final moods = await FirestoreService.getMoodEntries('uid_alice');
      expect(moods.length, 2);
      final cloudMoodsSnap = await fakeFirestore.collection('users/uid_alice/moodCheckIns').get();
      expect(cloudMoodsSnap.docs.length, 2);

      // 3. Mindy chat session and messages
      final msg = ChatMessage(
        id: 'msg_1',
        text: 'Feeling focused today',
        isUser: true,
        timestamp: DateTime.now(),
        language: 'English',
      );
      await FirestoreService.saveChatMessage('uid_alice', msg);
      await FirestoreService.saveChatMessage('uid_alice', msg); // duplicate
      final msgs = await FirestoreService.getChatMessages('uid_alice');
      expect(msgs.length, 1);
      final sessionDoc = await fakeFirestore.doc('users/uid_alice/mindySessions/default').get();
      expect(sessionDoc.exists, true);

      // 4. Digital Garden state
      final gardenRepo = GardenRepository();
      final garden = await gardenRepo.getGardenState('uid_alice');
      final updatedGarden = await gardenRepo.setWeather('uid_alice', GardenWeather.evening);
      expect(updatedGarden.weather, GardenWeather.evening);
      final gardenDoc = await fakeFirestore.doc('users/uid_alice/digitalGarden/state').get();
      expect(gardenDoc.exists, true);
      expect(gardenDoc.data()?['ownerUid'], 'uid_alice');
      expect(gardenDoc.data()?['weather'], 'evening');
      expect(garden.plants.length, 3);

      // 5. Activity completions & XP summary
      final activityRepo = ActivityRepository();
      await activityRepo.logActivityCompletion(
        'uid_alice',
        ActivityCompletionRecord(
          id: 'act_500',
          activityId: 'guided-breathing',
          activityTitle: 'Bubble Breathing',
          completedAt: DateTime.now(),
          durationSeconds: 180,
          userFeedback: 'helpful',
        ),
      );
      final completions = await activityRepo.getRecentCompletions('uid_alice');
      expect(completions.length, 1);
      final prefDoc = await fakeFirestore.doc('users/uid_alice/activityPreferences/summary').get();
      expect(prefDoc.data()?['totalActivityXP'], 50);

      // 6. Digital Twin progress
      final twinRepo = DigitalTwinRepository();
      final twin = await twinRepo.getTwinProfile('uid_alice');
      expect(twin.totalCheckIns, 2);
      final twinDoc = await fakeFirestore.doc('users/uid_alice/digitalTwin/state').get();
      expect(twinDoc.exists, true);
      expect(twinDoc.data()?['totalCheckIns'], 2);

      // 7. Wellness reports
      final insightsRepo = InsightsRepository();
      final report = await insightsRepo.getReportForUser('uid_alice', 'Weekly');
      expect(report.totalSteps, greaterThanOrEqualTo(0));
      final reportDoc = await fakeFirestore.doc('users/uid_alice/progressReports/weekly').get();
      expect(reportDoc.exists, true);

      // 8. Wearable readings & device connections
      final wearableRepo = WearableRepository();
      const device = BleDeviceInfo(id: 'AA:BB:CC:11:22', name: 'MindTwin Band', rssi: -55);
      await wearableRepo.saveDeviceConnection('uid_alice', device: device, connected: true);
      await wearableRepo.saveReading(
        'uid_alice',
        SensorData(
          heartRate: 74,
          spo2: 98.5,
          eda: 3.1,
          activity: 'Resting',
          steps: 5200,
          skinTemperature: 34.4,
          timestamp: DateTime(2026, 12, 3, 21, 0),
          isSimulated: false,
        ),
      );
      final readings = await wearableRepo.getRecentReadings('uid_alice');
      expect(readings.length, 1);
      final connDocs = await wearableRepo.getDeviceConnections('uid_alice');
      expect(connDocs.length, 1);
    });

    test('Offline writes queue locally and synchronize seamlessly once online', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final mockUser = MockUser(uid: 'uid_offline_test', email: 'off@mindtwin.ai');
      final mockAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      // Go offline
      FirestoreService.simulateCloudOffline = true;
      final offlineMood = MoodEntry(
        id: 'mood_offline_1',
        userId: 'uid_offline_test',
        mood: 'Stressed',
        intensity: 6,
        timestamp: DateTime.now(),
      );
      await FirestoreService.saveMoodEntry('uid_offline_test', offlineMood);

      // Cached locally, queued for sync, not yet in cloud
      expect(await FirestoreService.getPendingSyncCount('uid_offline_test'), 1);
      final cachedOffline = await FirestoreService.getMoodEntries('uid_offline_test');
      expect(cachedOffline.length, 1);
      final cloudBefore = await fakeFirestore
          .collection('users/uid_offline_test/moodCheckIns')
          .get();
      expect(cloudBefore.docs.isEmpty, true);

      // Come back online -> reading flushes queued ops
      FirestoreService.simulateCloudOffline = false;
      await FirestoreService.getMoodEntries('uid_offline_test');

      expect(await FirestoreService.getPendingSyncCount('uid_offline_test'), 0);
      final cloudAfter = await fakeFirestore
          .collection('users/uid_offline_test/moodCheckIns')
          .get();
      expect(cloudAfter.docs.length, 1);
      expect(cloudAfter.docs.first.id, 'mood_offline_1');
    });

    test('User data remains strictly isolated between distinct UIDs', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final userA = MockUser(uid: 'uid_user_a', email: 'a@mindtwin.ai');
      final mockAuthA = MockFirebaseAuth(mockUser: userA, signedIn: true);
      FirebaseConfig.configureForTesting(auth: mockAuthA, firestore: fakeFirestore);

      await FirestoreService.saveMoodEntry(
        'uid_user_a',
        MoodEntry(
          id: 'mood_a1',
          userId: 'uid_user_a',
          mood: 'Happy',
          intensity: 9,
          timestamp: DateTime.now(),
        ),
      );

      // Switch to User B
      final userB = MockUser(uid: 'uid_user_b', email: 'b@mindtwin.ai');
      final mockAuthB = MockFirebaseAuth(mockUser: userB, signedIn: true);
      FirebaseConfig.configureForTesting(auth: mockAuthB, firestore: fakeFirestore);

      final userBMoods = await FirestoreService.getMoodEntries('uid_user_b');
      expect(userBMoods, isEmpty);
    });

    test('Legacy pre-Firebase local data migrates to authenticated Firebase UID without duplicates', () async {
      final fakeFirestore = FakeFirebaseFirestore();

      // Pre-existing local user data under legacy deterministic email UID before Firebase sign-in
      const legacyEmail = 'legacy@mindtwin.ai';
      final legacyUid = 'usr_${legacyEmail.hashCode.abs()}';

      FirebaseConfig.resetForTesting();
      final localAuth = FirebaseAuthService();
      await localAuth.register(
        fullName: 'Legacy User',
        email: legacyEmail,
        password: 'OldPassword1',
        age: 26,
        preferredLanguage: 'English',
      );
      await FirestoreService.saveMoodEntry(
        legacyUid,
        MoodEntry(
          id: 'mood_legacy_1',
          userId: legacyUid,
          mood: 'Calm',
          intensity: 7,
          notes: 'Pre-cloud check-in',
          timestamp: DateTime.now().subtract(const Duration(days: 1)),
        ),
      );
      await localAuth.logout();

      // Now sign in / register with real Firebase UID for same email
      final mockFbUser = MockUser(uid: 'fb_real_uid_77', email: legacyEmail, displayName: 'Legacy User');
      final mockAuth = MockFirebaseAuth(mockUser: mockFbUser, signedIn: true);
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      await FirestoreService.migrateLegacyDataToUid(
        email: legacyEmail,
        targetUid: 'fb_real_uid_77',
      );
      // Calling second time stays idempotent with zero duplicates
      await FirestoreService.migrateLegacyDataToUid(
        email: legacyEmail,
        targetUid: 'fb_real_uid_77',
      );

      final migratedMoods = await FirestoreService.getMoodEntries('fb_real_uid_77');
      expect(migratedMoods.length, 1);
      expect(migratedMoods.first.id, 'mood_legacy_1');
      expect(migratedMoods.first.userId, 'fb_real_uid_77');

      final cloudSnap = await fakeFirestore
          .collection('users/fb_real_uid_77/moodCheckIns')
          .get();
      expect(cloudSnap.docs.length, 1);
    });
  });
}
