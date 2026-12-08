import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/app/app.dart';
import 'package:mindtwin_ai/core/constants/app_constants.dart';
import 'package:mindtwin_ai/core/errors/failures.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/authentication/presentation/screens/splash_screen.dart';
import 'package:mindtwin_ai/features/authentication/presentation/screens/welcome_screen.dart';
import 'package:mindtwin_ai/features/garden/domain/garden_models.dart';
import 'package:mindtwin_ai/features/home/presentation/screens/home_dashboard_screen.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/repositories/garden_repository.dart';
import 'package:mindtwin_ai/repositories/insights_repository.dart';
import 'package:mindtwin_ai/services/firebase/firebase_auth_service.dart';
import 'package:mindtwin_ai/services/firebase/firebase_config.dart';
import 'package:mindtwin_ai/services/firebase/firestore_service.dart';
import 'package:mindtwin_ai/services/notifications/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotificationBridge implements NotificationBridge {
  int scheduledCount = 0;
  int cancelledAllCount = 0;

  @override
  Future<bool> cancelAllReminders(List<int> ids) async {
    cancelledAllCount++;
    return true;
  }

  @override
  Future<bool> cancelReminder(int id) async => true;

  @override
  Future<bool> hasNotificationPermission() async => true;

  @override
  Future<bool> initializeChannel() async => true;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<bool> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    scheduledCount++;
    return true;
  }

  @override
  Future<bool> showNow({
    required int id,
    required String title,
    required String body,
  }) async =>
      true;
}

// ignore: must_be_immutable
class _TokenBehaviorMockUser extends MockUser {
  final Future<String> Function([bool forceRefresh])? onGetIdToken;

  _TokenBehaviorMockUser({
    required super.uid,
    super.email,
    super.displayName,
    this.onGetIdToken,
  });

  @override
  Future<String> getIdToken([bool forceRefresh = false]) {
    if (onGetIdToken != null) {
      return onGetIdToken!(forceRefresh);
    }
    return super.getIdToken(forceRefresh);
  }
}

Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 6),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) {
      // Allow GoRouter's Material transition (~300ms) + unmount frame to finish.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 50));
      return;
    }
  }
  await tester.pump();
  expect(finder, findsOneWidget);
}

Future<ProviderContainer> pumpFreshApp(
  WidgetTester tester, {
  Key? scopeKey,
}) async {
  // Unmount any previous app tree first so lifecycle teardown mimics process exit.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));

  final key = scopeKey ?? UniqueKey();
  await tester.pumpWidget(
    ProviderScope(
      key: key,
      child: const MindTwinApp(),
    ),
  );
  await tester.pump();

  final element = tester.element(find.byType(MindTwinApp));
  return ProviderScope.containerOf(element);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Map<String, String> secureStore = {};
  const secureChannel =
      MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

  Future<Object?> defaultSecureHandler(MethodCall call) async {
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
  }

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, defaultSecureHandler);
  });

  final _FakeNotificationBridge fakeNotificationBridge =
      _FakeNotificationBridge();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    secureStore.clear();
    FirestoreService.simulateCloudOffline = false;
    FirestoreService.lastCloudError = null;
    FirebaseConfig.resetForTesting();
    fakeNotificationBridge.scheduledCount = 0;
    fakeNotificationBridge.cancelledAllCount = 0;
    NotificationService.setBridgeForTesting(fakeNotificationBridge);
  });

  tearDown(() {
    FirestoreService.simulateCloudOffline = false;
    FirestoreService.lastCloudError = null;
    FirebaseConfig.resetForTesting();
    NotificationService.resetBridge();
    secureStore.clear();
  });

  group('MindTwin AI Authentication Session Persistence Suite', () {
    testWidgets(
      'Scenario 1: First-time registration redirects directly to personalized dashboard without plaintext secrets in SharedPreferences',
      (WidgetTester tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        final mockAuth = MockFirebaseAuth();
        FirebaseConfig.configureForTesting(
          auth: mockAuth,
          firestore: fakeFirestore,
        );

        final container = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(WelcomeScreen));

        // Register first-time user with DOB + Female gender
        await container.read(authStateProvider.notifier).register(
              fullName: 'Ananya Verma',
              email: 'ananya@mindtwin.ai',
              password: 'Password!2026',
              dateOfBirth: DateTime(2001, 5, 14),
              gender: UserGender.female,
              preferredLanguage: 'English',
            );

        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));
        expect(find.byType(WelcomeScreen), findsNothing);
        expect(find.textContaining('Ananya'), findsWidgets);

        final currentUser = container.read(authStateProvider).value;
        expect(currentUser, isNotNull);
        expect(currentUser!.gender, UserGender.female);

        // Ensure passwords or tokens are never stored in plain SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(AppConstants.keyAuthToken), isNull);
        for (final k in prefs.getKeys()) {
          final v = prefs.get(k)?.toString() ?? '';
          expect(v.contains('Password!2026'), isFalse);
          expect(k.contains('local_auth_cred'), isFalse);
        }
      },
    );

    testWidgets(
      'Scenario 2: Close app and reopen restores persisted Firebase session straight to dashboard with user data',
      (WidgetTester tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        final mockAuth = MockFirebaseAuth();
        FirebaseConfig.configureForTesting(
          auth: mockAuth,
          firestore: fakeFirestore,
        );

        // Session 1: register and create mood + garden data
        final container1 = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(WelcomeScreen));

        await container1.read(authStateProvider.notifier).register(
              fullName: 'Riya Patel',
              email: 'riya@mindtwin.ai',
              password: 'StrongPassword#1',
              dateOfBirth: DateTime(2000, 8, 22),
              gender: UserGender.female,
              preferredLanguage: 'Hindi',
            );
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        final uid = container1.read(authStateProvider).value!.id;
        await FirestoreService.saveMoodEntry(
          uid,
          MoodEntry(
            id: 'mood_riya_1',
            userId: uid,
            mood: 'Calm',
            intensity: 8,
            notes: 'Evening walk',
            emotionTags: const ['Calm'],
            timestamp: DateTime.now(),
          ),
        );
        await GardenRepository().setWeather(uid, GardenWeather.evening);

        // Simulate app closure + reopen: brand-new ProviderScope, same persistent storage & Firebase auth session
        final container2 = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        expect(find.byType(WelcomeScreen), findsNothing);
        expect(find.textContaining('Riya'), findsWidgets);
        expect(container2.read(authStateProvider).value?.id, uid);
        expect(container2.read(moodEntriesProvider), hasLength(1));
        expect(
          container2.read(gardenStateProvider).value?.weather,
          GardenWeather.evening,
        );
      },
    );

    testWidgets(
      'Scenario 3a: Force-stop & cold process start with Firebase SDK session restores dashboard cleanly even if in-memory & profile caches were cleared',
      (WidgetTester tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        final mockUser = MockUser(
          uid: 'uid_arjun_force_stop',
          email: 'arjun@mindtwin.ai',
          displayName: 'Arjun Nair',
        );
        final mockAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
        FirebaseConfig.configureForTesting(
          auth: mockAuth,
          firestore: fakeFirestore,
        );

        // Seed Cloud Firestore directly (simulating previous session flushed to cloud before force-stop)
        final profile = UserModel(
          id: 'uid_arjun_force_stop',
          email: 'arjun@mindtwin.ai',
          fullName: 'Arjun Nair',
          dateOfBirth: DateTime(1999, 2, 10),
          gender: UserGender.male,
          preferredLanguage: 'Malayalam',
          createdAt: DateTime(2026, 1, 1),
        );
        await fakeFirestore
            .collection('users')
            .doc(profile.id)
            .set(profile.toMap());
        await fakeFirestore
            .collection('users')
            .doc(profile.id)
            .collection('moodCheckIns')
            .doc('mood_arjun_cloud')
            .set(
              MoodEntry(
                id: 'mood_arjun_cloud',
                userId: profile.id,
                mood: 'Happy',
                intensity: 9,
                notes: 'Restored after force-stop',
                emotionTags: const ['Grateful'],
                timestamp: DateTime.now(),
              ).toMap(),
            );

        // Unmount previous tree cleanly & start fresh ProviderScope (cold process)
        final container = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        expect(find.byType(WelcomeScreen), findsNothing);
        expect(find.textContaining('Arjun'), findsWidgets);
        final restored = container.read(authStateProvider).value;
        expect(restored?.id, 'uid_arjun_force_stop');
        expect(restored?.gender, UserGender.male);
        expect(container.read(moodEntriesProvider), hasLength(1));
      },
    );

    testWidgets(
      'Scenario 3b: Force-stop & reopen in local fallback mode (unconfigured Firebase APK) restores persisted session directly to dashboard',
      (WidgetTester tester) async {
        FirebaseConfig.resetForTesting(); // No native Firebase config

        // Run 1: user registers and logs in locally
        final container1 = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(WelcomeScreen));
        await container1.read(authStateProvider.notifier).register(
              fullName: 'Kavya Rao',
              email: 'kavya@mindtwin.ai',
              password: 'LocalPassword9!',
              dateOfBirth: DateTime(2002, 7, 19),
              gender: UserGender.female,
              preferredLanguage: 'Kannada',
            );
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        // Force-stop / fresh process start while remaining unconfigured
        final container2 = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        expect(find.byType(WelcomeScreen), findsNothing);
        expect(find.textContaining('Kavya'), findsWidgets);
        expect(
          container2.read(authStateProvider).value?.email,
          'kavya@mindtwin.ai',
        );
      },
    );

    testWidgets(
      'Scenario 4: Simulated Android device reboot re-initializes Firebase, syncs reminders, and preserves profile & wellness data',
      (WidgetTester tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        final mockUser = MockUser(
          uid: 'uid_reboot_test',
          email: 'meera@mindtwin.ai',
          displayName: 'Meera Joshi',
        );
        final mockAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
        FirebaseConfig.configureForTesting(
          auth: mockAuth,
          firestore: fakeFirestore,
        );

        final storedUser = UserModel(
          id: 'uid_reboot_test',
          email: 'meera@mindtwin.ai',
          fullName: 'Meera Joshi',
          dateOfBirth: DateTime(1998, 11, 3),
          gender: UserGender.female,
          profilePreferences: const {
            'reminders': {
              'notificationsEnabled': true,
              'reminders': [
                {
                  'id': 'mood_daily',
                  'notificationId': 1001,
                  'title': 'Daily Mood Check-in',
                  'body': 'Check in calmly',
                  'hour': 8,
                  'minute': 15,
                  'type': 'Mood Reminder',
                  'enabled': true,
                }
              ],
            },
          },
          createdAt: DateTime(2026, 2, 1),
        );
        await FirestoreService.saveUserProfile(storedUser);
        await GardenRepository().claimChallenge(storedUser.id, 'reboot_xp', 140);

        // Reboot simulation: re-run startup hooks, remount fresh ProviderScope
        await FirebaseConfig.initialize();
        await NotificationService.syncSchedules();

        final containerAfterReboot = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));
        expect(fakeNotificationBridge.scheduledCount, greaterThanOrEqualTo(1));

        final restoredUser = containerAfterReboot.read(authStateProvider).value;
        expect(restoredUser?.id, 'uid_reboot_test');
        expect(restoredUser?.dateOfBirth, DateTime(1998, 11, 3));
        expect(restoredUser?.gender, UserGender.female);
        expect(
          containerAfterReboot.read(gardenStateProvider).value?.lifetimeGardenXP,
          greaterThanOrEqualTo(140),
        );
      },
    );

    testWidgets(
      'Scenario 5: Explicit Logout clears session, opens Welcome/Login, keeps user data intact, and subsequent reopen stays signed out',
      (WidgetTester tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        final mockAuth = MockFirebaseAuth();
        FirebaseConfig.configureForTesting(
          auth: mockAuth,
          firestore: fakeFirestore,
        );

        final container1 = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(WelcomeScreen));

        await container1.read(authStateProvider.notifier).register(
              fullName: 'Devika Sen',
              email: 'devika@mindtwin.ai',
              password: 'LogoutPass123!',
              dateOfBirth: DateTime(2000, 1, 25),
              gender: UserGender.female,
              preferredLanguage: 'English',
            );
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        final uid = container1.read(authStateProvider).value!.id;
        await FirestoreService.saveMoodEntry(
          uid,
          MoodEntry(
            id: 'mood_preserve_on_logout',
            userId: uid,
            mood: 'Peaceful',
            intensity: 9,
            notes: 'Must survive explicit logout',
            emotionTags: const ['Calm'],
            timestamp: DateTime.now(),
          ),
        );

        // Explicit Logout
        await container1.read(authStateProvider.notifier).logout();
        await pumpUntilFound(tester, find.byType(WelcomeScreen));

        expect(container1.read(authStateProvider).value, isNull);
        expect(mockAuth.currentUser, isNull);
        expect(secureStore[AppConstants.keyAuthToken], isNull);

        // Verify cloud record is NOT wiped on logout
        final cloudMoods =
            await fakeFirestore.collection('users/$uid/moodCheckIns').get();
        expect(cloudMoods.docs, hasLength(1));

        // Reopen app after logout -> MUST remain on Welcome/Login (not dashboard)
        final container2 = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(WelcomeScreen));
        expect(find.byType(HomeDashboardScreen), findsNothing);
        expect(container2.read(authStateProvider).value, isNull);
      },
    );

    testWidgets(
      'Scenario 6: Account switch restores strictly the newly logged-in UID data with zero leakage from previous user',
      (WidgetTester tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        final userA = MockUser(
          uid: 'uid_account_a',
          email: 'usera@mindtwin.ai',
          displayName: 'User Alpha',
        );
        final authA = MockFirebaseAuth(mockUser: userA, signedIn: true);
        FirebaseConfig.configureForTesting(
          auth: authA,
          firestore: fakeFirestore,
        );

        // Seed User A in Firestore
        await fakeFirestore.collection('users').doc('uid_account_a').set(
              UserModel(
                id: 'uid_account_a',
                email: 'usera@mindtwin.ai',
                fullName: 'User Alpha',
                dateOfBirth: DateTime(1999, 4, 12),
                gender: UserGender.female,
                createdAt: DateTime(2026, 1, 1),
              ).toMap(),
            );
        await FirestoreService.saveMoodEntry(
          'uid_account_a',
          MoodEntry(
            id: 'mood_a_secret',
            userId: 'uid_account_a',
            mood: 'Stressed',
            intensity: 3,
            notes: 'Alpha private note',
            emotionTags: const ['Overwhelmed'],
            timestamp: DateTime.now(),
          ),
        );
        await GardenRepository().claimChallenge('uid_account_a', 'alpha_xp', 320);

        final containerA = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));
        expect(find.textContaining('Alpha'), findsWidgets);

        await containerA.read(authStateProvider.notifier).logout();
        await pumpUntilFound(tester, find.byType(WelcomeScreen));

        // Now log in as User B in a fresh FirebaseAuth session backed by same device/Firestore
        final userB = MockUser(
          uid: 'uid_account_b',
          email: 'userb@mindtwin.ai',
          displayName: 'Vikram Beta',
        );
        final authB = MockFirebaseAuth(mockUser: userB, signedIn: false);
        FirebaseConfig.configureForTesting(
          auth: authB,
          firestore: fakeFirestore,
        );
        await fakeFirestore.collection('users').doc('uid_account_b').set(
              UserModel(
                id: 'uid_account_b',
                email: 'userb@mindtwin.ai',
                fullName: 'Vikram Beta',
                dateOfBirth: DateTime(2001, 9, 8),
                gender: UserGender.male,
                createdAt: DateTime(2026, 1, 2),
              ).toMap(),
            );

        // Sign in User B cleanly
        final authServiceB = FirebaseAuthService(firebaseAuth: authB);
        await authServiceB.login(
          email: 'userb@mindtwin.ai',
          password: 'PasswordB123!',
        );

        // Reopen app -> restores User B dashboard with zero User A data
        final containerB = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        expect(find.textContaining('Vikram'), findsWidgets);
        expect(find.textContaining('Alpha'), findsNothing);
        expect(containerB.read(authStateProvider).value?.id, 'uid_account_b');
        expect(
          containerB.read(authStateProvider).value?.gender,
          UserGender.male,
        );
        expect(containerB.read(moodEntriesProvider), isEmpty);
        final reportB =
            await InsightsRepository().getReportForUser('uid_account_b', 'Weekly');
        expect(reportB.moodCheckInsCount, 0);
      },
    );

    testWidgets(
      'Scenario 7: Expired or revoked Firebase session clears invalid credentials cleanly and prompts Sign In instead of faking a session',
      (WidgetTester tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        final revokedUser = _TokenBehaviorMockUser(
          uid: 'uid_revoked',
          email: 'revoked@mindtwin.ai',
          displayName: 'Revoked User',
          onGetIdToken: ([bool forceRefresh = false]) async {
            throw FirebaseAuthException(
              code: 'user-token-expired',
              message: 'The user token has expired or been revoked.',
            );
          },
        );
        final mockAuth =
            MockFirebaseAuth(mockUser: revokedUser, signedIn: true);
        FirebaseConfig.configureForTesting(
          auth: mockAuth,
          firestore: fakeFirestore,
        );

        final container = await pumpFreshApp(tester);
        await pumpUntilFound(
          tester,
          find.byKey(const Key('splash_session_error_card')),
        );

        expect(find.byType(SplashScreen), findsOneWidget);
        expect(find.byType(HomeDashboardScreen), findsNothing);
        expect(container.read(authStateProvider).hasError, isTrue);
        expect(container.read(authStateProvider).error, isA<AuthFailure>());
        expect(mockAuth.currentUser, isNull);
        expect(secureStore[AppConstants.keyAuthToken], isNull);

        // User taps Sign In to acknowledge and re-authenticate cleanly
        await tester.tap(find.byKey(const Key('splash_sign_in_btn')));
        await pumpUntilFound(tester, find.byType(WelcomeScreen));
        expect(container.read(authStateProvider).value, isNull);
      },
    );

    testWidgets(
      'Scenario 8: Reopen offline preserves valid authenticated session and restores cached profile, moods, and XP to dashboard',
      (WidgetTester tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        final offlineTokenUser = _TokenBehaviorMockUser(
          uid: 'uid_offline_ok',
          email: 'offline@mindtwin.ai',
          displayName: 'Neha Offline',
          onGetIdToken: ([bool forceRefresh = false]) async {
            throw FirebaseAuthException(
              code: 'network-request-failed',
              message: 'No internet connection.',
            );
          },
        );
        final mockAuth = MockFirebaseAuth(
          mockUser: offlineTokenUser,
          signedIn: true,
        );
        FirebaseConfig.configureForTesting(
          auth: mockAuth,
          firestore: fakeFirestore,
        );

        // Seed cached profile + mood + garden XP while online previously
        await FirestoreService.saveUserProfile(
          UserModel(
            id: 'uid_offline_ok',
            email: 'offline@mindtwin.ai',
            fullName: 'Neha Offline',
            dateOfBirth: DateTime(2000, 12, 1),
            gender: UserGender.female,
            createdAt: DateTime(2026, 1, 5),
          ),
        );
        await FirestoreService.saveMoodEntry(
          'uid_offline_ok',
          MoodEntry(
            id: 'mood_offline_cached',
            userId: 'uid_offline_ok',
            mood: 'Calm',
            intensity: 8,
            notes: 'Cached before airplane mode',
            emotionTags: const ['Calm'],
            timestamp: DateTime.now(),
          ),
        );
        await GardenRepository().claimChallenge('uid_offline_ok', 'offline_xp', 95);

        // Turn device offline before cold reopen
        FirestoreService.simulateCloudOffline = true;

        final container = await pumpFreshApp(tester);
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        expect(find.byType(WelcomeScreen), findsNothing);
        expect(find.textContaining('Neha'), findsWidgets);
        expect(container.read(authStateProvider).value?.id, 'uid_offline_ok');
        expect(container.read(moodEntriesProvider), hasLength(1));
        expect(
          container.read(gardenStateProvider).value?.lifetimeGardenXP,
          greaterThanOrEqualTo(95),
        );
      },
    );

    testWidgets(
      'Scenario 9: Firebase initialization failure surfaces recoverable Retry UI instead of creating a silent fake session',
      (WidgetTester tester) async {
        FirebaseConfig.simulateInitFailure = true;
        await FirebaseConfig.initialize();

        final container = await pumpFreshApp(tester);
        await pumpUntilFound(
          tester,
          find.byKey(const Key('splash_session_error_card')),
        );

        expect(find.byType(SplashScreen), findsOneWidget);
        expect(find.byType(HomeDashboardScreen), findsNothing);
        expect(container.read(authStateProvider).hasError, isTrue);
        expect(container.read(authStateProvider).error, isA<AuthFailure>());
        expect(container.read(authStateProvider).valueOrNull, isNull);

        // Now resolve Firebase init issue and tap Retry -> restores authentic session seamlessly
        final fakeFirestore = FakeFirebaseFirestore();
        final mockUser = MockUser(
          uid: 'uid_retry_ok',
          email: 'retry@mindtwin.ai',
          displayName: 'Sonia Retry',
        );
        final mockAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
        FirebaseConfig.simulateInitFailure = false;
        FirebaseConfig.configureForTesting(
          auth: mockAuth,
          firestore: fakeFirestore,
        );
        await fakeFirestore.collection('users').doc('uid_retry_ok').set(
              UserModel(
                id: 'uid_retry_ok',
                email: 'retry@mindtwin.ai',
                fullName: 'Sonia Retry',
                dateOfBirth: DateTime(2001, 3, 21),
                gender: UserGender.female,
                createdAt: DateTime(2026, 2, 1),
              ).toMap(),
            );

        await tester.tap(find.byKey(const Key('splash_retry_btn')));
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        expect(find.textContaining('Sonia'), findsWidgets);
        expect(container.read(authStateProvider).value?.id, 'uid_retry_ok');
      },
    );

    testWidgets(
      'Scenario 10: Temporary network error on init surfaces distinct connection card, preserves cached user data, and Retry restores session',
      (WidgetTester tester) async {
        final cachedProfile = UserModel(
          id: 'uid_net_retry',
          email: 'netretry@mindtwin.ai',
          fullName: 'Vikram Net',
          dateOfBirth: DateTime(1999, 5, 12),
          gender: UserGender.male,
          createdAt: DateTime(2026, 2, 10),
        );
        await FirestoreService.saveUserProfile(cachedProfile);

        FirebaseConfig.simulateNetworkInitFailure = true;
        await FirebaseConfig.initialize();

        final container = await pumpFreshApp(tester);
        await pumpUntilFound(
          tester,
          find.byKey(const Key('splash_session_error_card')),
        );

        expect(find.text('Connection Issue During Restore'), findsOneWidget);
        expect(find.text('Session Restoration Paused'), findsNothing);
        final err = container.read(authStateProvider).error;
        expect(err, isA<AuthFailure>());
        expect((err as AuthFailure).code, 'network-unavailable');

        // Cached user profile stays intact on disk
        final preserved = await FirestoreService.getUserProfile('uid_net_retry');
        expect(preserved?.fullName, 'Vikram Net');

        // Recover connectivity and tap Retry -> restores authenticated session
        final fakeFirestore = FakeFirebaseFirestore();
        final mockUser = MockUser(
          uid: 'uid_net_retry',
          email: 'netretry@mindtwin.ai',
          displayName: 'Vikram Net',
        );
        final mockAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
        FirebaseConfig.simulateNetworkInitFailure = false;
        FirebaseConfig.configureForTesting(
          auth: mockAuth,
          firestore: fakeFirestore,
        );
        await fakeFirestore
            .collection('users')
            .doc('uid_net_retry')
            .set(cachedProfile.toMap());

        await tester.tap(find.byKey(const Key('splash_retry_btn')));
        await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

        expect(find.textContaining('Vikram'), findsWidgets);
        expect(container.read(authStateProvider).value?.id, 'uid_net_retry');
      },
    );

    testWidgets(
      'Scenario 11: Secure storage failure on startup does not crash app and still restores signed-in Firebase session',
      (WidgetTester tester) async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(secureChannel, (MethodCall call) async {
          throw PlatformException(
            code: 'SECURE_STORAGE_FAILED',
            message: 'Simulated StorageCipher failure during ${call.method}',
          );
        });

        try {
          await expectLater(FirebaseConfig.saveToken('token-123'), completes);
          expect(await FirebaseConfig.getToken(), isNull);
          await expectLater(FirebaseConfig.clearAuth(), completes);

          final fakeFirestore = FakeFirebaseFirestore();
          final profile = UserModel(
            id: 'uid_secure_fallback',
            email: 'resilient@mindtwin.ai',
            fullName: 'Ananya Resilient',
            dateOfBirth: DateTime(2000, 8, 15),
            gender: UserGender.female,
            createdAt: DateTime(2026, 2, 20),
          );
          await fakeFirestore
              .collection('users')
              .doc('uid_secure_fallback')
              .set(profile.toMap());

          final mockUser = MockUser(
            uid: 'uid_secure_fallback',
            email: 'resilient@mindtwin.ai',
            displayName: 'Ananya Resilient',
          );
          final mockAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
          FirebaseConfig.configureForTesting(
            auth: mockAuth,
            firestore: fakeFirestore,
          );

          final container = await pumpFreshApp(tester);
          await pumpUntilFound(tester, find.byType(HomeDashboardScreen));

          expect(find.textContaining('Ananya'), findsWidgets);
          expect(
            container.read(authStateProvider).value?.id,
            'uid_secure_fallback',
          );
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(secureChannel, defaultSecureHandler);
        }
      },
    );
  });
}
