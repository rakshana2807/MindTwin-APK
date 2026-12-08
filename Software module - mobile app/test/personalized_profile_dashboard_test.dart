import 'dart:io';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/core/utils/validators.dart';
import 'package:mindtwin_ai/features/activities/domain/activity_models.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/authentication/presentation/screens/complete_profile_screen.dart';
import 'package:mindtwin_ai/features/authentication/presentation/screens/register_screen.dart';
import 'package:mindtwin_ai/features/digital_twin/presentation/screens/digital_twin_screen.dart';
import 'package:mindtwin_ai/features/digital_twin/presentation/widgets/twin_3d_viewer_widget.dart';
import 'package:mindtwin_ai/features/digital_twin/presentation/widgets/twin_avatar_portrait.dart';
import 'package:mindtwin_ai/features/digital_twin/presentation/widgets/twin_webgl_controller.dart';
import 'package:mindtwin_ai/features/gamification/domain/gamification_models.dart';
import 'package:mindtwin_ai/features/gamification/presentation/widgets/digital_twin_avatar_card.dart';
import 'package:mindtwin_ai/features/garden/domain/garden_models.dart';
import 'package:mindtwin_ai/features/home/presentation/screens/home_dashboard_screen.dart';
import 'package:mindtwin_ai/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:mindtwin_ai/features/profile/presentation/screens/profile_screen.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/services/firebase/firebase_auth_service.dart';
import 'package:mindtwin_ai/services/firebase/firebase_config.dart';
import 'package:mindtwin_ai/services/firebase/firestore_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    FirestoreService.lastCloudError = null;
    FirebaseConfig.resetForTesting();
    secureStore.clear();
  });

  group('1. Date of Birth, Dynamic Age & Gender Profile Validation', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      secureStore.clear();
    });

    test('Age calculates accurately across birthdays and rejects future DOB', () {
      final refDate = DateTime(2026, 6, 15);
      // Birthday already passed in 2026 (March 10, 2002 -> 24)
      expect(
        UserModel.calculateAge(DateTime(2002, 3, 10), now: refDate),
        24,
      );
      // Birthday later in 2026 (Oct 20, 2002 -> still 23)
      expect(
        UserModel.calculateAge(DateTime(2002, 10, 20), now: refDate),
        23,
      );

      // Future date prevented
      expect(
        Validators.validateDateOfBirth(DateTime(2027, 1, 1), now: refDate),
        isNotNull,
      );
      // Missing date prevented
      expect(Validators.validateDateOfBirth(null, now: refDate), isNotNull);
      // Valid adult DOB accepted
      expect(
        Validators.validateDateOfBirth(DateTime(2000, 1, 15), now: refDate),
        isNull,
      );
    });

    test('Gender determines Digital Twin type and stays immutable across updates', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final mockAuth = MockFirebaseAuth();
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      final service = FirebaseAuthService(firebaseAuth: mockAuth);
      final dob = DateTime(2001, 2, 10);
      final user = await service.register(
        fullName: 'Ananya Rao',
        email: 'ananya@mindtwin.ai',
        password: 'Password123!',
        dateOfBirth: dob,
        gender: UserGender.female,
        preferredLanguage: 'English',
      );

      expect(user.gender, UserGender.female);
      expect(user.digitalTwinType, 'female');
      expect(user.resolvedTwinAppearance, CharacterAppearancePreference.female);
      expect(user.age, UserModel.calculateAge(dob));
      expect(user.needsProfileCompletion, false);

      // Attempt to overwrite profile with altered gender or copyWith
      final tampered = UserModel(
        id: user.id,
        email: user.email,
        fullName: 'Ananya R.',
        dateOfBirth: user.dateOfBirth,
        gender: UserGender.male,
        preferredLanguage: 'Tamil (தமிழ்)',
        createdAt: user.createdAt,
      );
      await service.updateUserProfile(tampered);

      final reloaded = await service.getCurrentUser();
      expect(reloaded?.fullName, 'Ananya R.');
      expect(reloaded?.preferredLanguage, 'Tamil (தமிழ்)');
      // Fixed gender & Digital Twin type must remain female!
      expect(reloaded?.gender, UserGender.female);
      expect(reloaded?.digitalTwinType, 'female');
    });

    test('Version 1 legacy profile preserves progress and detects one-time completion', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final mockFbUser =
          MockUser(uid: 'uid_legacy_v1', email: 'v1@mindtwin.ai', displayName: 'Legacy User');
      final mockAuth = MockFirebaseAuth(mockUser: mockFbUser, signedIn: true);
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);

      // Seed V1 profile without dateOfBirth/gender + existing XP/garden
      await fakeFirestore.collection('users').doc('uid_legacy_v1').set({
        'id': 'uid_legacy_v1',
        'email': 'v1@mindtwin.ai',
        'fullName': 'Legacy User',
        'age': 25,
        'preferredLanguage': 'English',
        'createdAt': DateTime(2025, 1, 1).toIso8601String(),
      });
      await fakeFirestore.doc('users/uid_legacy_v1/digitalGarden/state').set({
        'ownerUid': 'uid_legacy_v1',
        'lifetimeGardenXP': 195,
        'totalWaterCount': 12,
      });

      final service = FirebaseAuthService(firebaseAuth: mockAuth);
      final loaded = await service.getCurrentUser();
      expect(loaded, isNotNull);
      expect(loaded!.dateOfBirth, isNull);
      expect(loaded.gender, isNull);
      expect(loaded.needsProfileCompletion, true);
      expect(loaded.age, 25); // Not overwritten with a fabricated age!

      final completed = await service.completeLegacyProfile(
        uid: 'uid_legacy_v1',
        dateOfBirth: DateTime(1999, 4, 20),
        gender: UserGender.male,
      );
      expect(completed.needsProfileCompletion, false);
      expect(completed.gender, UserGender.male);
      expect(completed.digitalTwinType, 'male');

      // Existing Garden XP preserved cleanly!
      final garden = await FirestoreService.getGardenState('uid_legacy_v1');
      expect(garden?['lifetimeGardenXP'], 195);
    });
  });

  group('2. Register, Edit Profile & Avatar Asset Resolution Widgets', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      secureStore.clear();
    });

    testWidgets('RegisterScreen shows DOB picker and Female/Male choices instead of manual Age', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: RegisterScreen()),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('register_dob_field')), findsOneWidget);
      expect(find.byKey(const Key('register_gender_female')), findsOneWidget);
      expect(find.byKey(const Key('register_gender_male')), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.text('Male'), findsOneWidget);
      expect(find.text('Age (e.g. 21)'), findsNothing);
    });

    testWidgets('CompleteProfileScreen renders cleanly for legacy V1 users', (tester) async {
      final legacyUser = UserModel(
        id: 'uid_v1_ui',
        email: 'legacy_ui@mindtwin.ai',
        fullName: 'Sam Legacy',
        age: 23,
        createdAt: DateTime(2025, 1, 1),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(legacyUser),
          ],
          child: const MaterialApp(home: CompleteProfileScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('ONE-TIME PERSONALIZATION'), findsOneWidget);
      expect(find.text('Welcome back, Sam'), findsOneWidget);
      expect(find.textContaining('All existing XP'), findsOneWidget);
    });

    testWidgets('Twin3DViewerWidget & TwinAvatarPortrait resolve 3D GLB female/male models with no cartoon PNGs and EditProfile locks gender', (tester) async {
      expect(
        TwinAvatarPortrait.assetPathForAppearance(CharacterAppearancePreference.female),
        'assets/avatars3d/female_twin.glb',
      );
      expect(
        TwinAvatarPortrait.assetPathForAppearance(CharacterAppearancePreference.male),
        'assets/avatars3d/male_twin.glb',
      );
      expect(
        Twin3DViewerWidget.modelAssetForAppearance(CharacterAppearancePreference.female),
        'assets/avatars3d/female_twin.glb',
      );
      expect(
        Twin3DViewerWidget.modelAssetForAppearance(CharacterAppearancePreference.male),
        'assets/avatars3d/male_twin.glb',
      );

      // Verify bundled 3D GLB & Three.js assets exist locally and flat cartoons are removed
      expect(File('assets/avatars3d/female_twin.glb').existsSync(), isTrue);
      expect(File('assets/avatars3d/male_twin.glb').existsSync(), isTrue);
      expect(File('assets/twin3d/twin_scene.html').existsSync(), isTrue);
      expect(File('assets/twin3d/GLTFLoader.js').existsSync(), isTrue);
      expect(File('assets/avatars/twin_female.png').existsSync(), isFalse);
      expect(File('assets/avatars/twin_male.png').existsSync(), isFalse);

      // Verify TwinWebGLController queues commands pre-ready and dispatches cleanly once ready
      final sent = <String>[];
      final ctrl = TwinWebGLController();
      ctrl.attach(postMessageRunner: sent.add);
      ctrl.setState(gender: 'female', mood: 'happy', stage: 2, framing: 'upper', dark: false);
      ctrl.setFraming('full');
      ctrl.zoom(-0.2);
      expect(sent, isEmpty);
      ctrl.markReady();
      expect(sent.length, 3);
      ctrl.handleSceneEvent({'type': 'modelLoaded', 'gender': 'female'});
      expect(ctrl.isLoaded, isTrue);
      expect(ctrl.loadedGender, 'female');
      ctrl.handleSceneEvent({'type': 'error', 'message': 'WebGL lost'});
      expect(ctrl.hasError, isTrue);
      ctrl.handleSceneEvent({'type': 'contextRestored'});
      expect(ctrl.hasError, isFalse);
      ctrl.dispose();

      final femaleUser = UserModel(
        id: 'u_f1',
        email: 'f@mindtwin.ai',
        fullName: 'Meera Nair',
        dateOfBirth: DateTime(2001, 5, 5),
        gender: UserGender.female,
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => _StaticAuthController(ref, femaleUser)),
          ],
          child: const MaterialApp(home: EditProfileScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('Female Digital Twin'), findsOneWidget);
      expect(find.text('Gender selection is fixed at registration'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    });
  });

  group('3. Unified XP, Logout/Login Restoration & Multi-User Isolation', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      secureStore.clear();
    });

    test('XP updates from activity, mini-game, watering & challenge, persists across logout/login, and isolates Cloud Firestore UIDs', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final authA = MockFirebaseAuth(
        mockUser: MockUser(uid: 'uid_priya_f', email: 'priya_iso@mindtwin.ai'),
        signedIn: false,
      );
      FirebaseConfig.configureForTesting(auth: authA, firestore: fakeFirestore);

      final containerA = ProviderContainer();
      addTearDown(containerA.dispose);

      // Register User A (Female)
      await containerA.read(authStateProvider.notifier).register(
            fullName: 'Priya Female',
            email: 'priya_iso@mindtwin.ai',
            password: 'Password123!',
            dateOfBirth: DateTime(2000, 3, 12),
            gender: UserGender.female,
            preferredLanguage: 'English',
          );
      final userA = containerA.read(currentUserProvider)!;
      expect(containerA.read(characterPreferenceProvider),
          CharacterAppearancePreference.female);

      await containerA.read(gardenStateProvider.notifier).loadGarden();
      await containerA.read(activityHistoryProvider.notifier).loadHistory();

      // Earn XP through: Mood (+10) -> Water Plant (+10) -> Activity/Mini-Game (+50) -> Challenge (+10) = 80 XP
      await containerA.read(moodEntriesProvider.notifier).addMood(
            mood: 'Calm',
            stressLevel: 3,
            notes: 'Feeling steady',
          );
      await containerA
          .read(gardenStateProvider.notifier)
          .waterPlant('plant-default-3');
      await containerA.read(activityHistoryProvider.notifier).logCompletion(
            ActivityCompletionRecord(
              id: 'game_priya_1',
              activityId: 'memory-match',
              activityTitle: 'Memory Match',
              completedAt: DateTime.now(),
              durationSeconds: 60,
              contextSnapshot: const {'score': 92, 'maxScore': 100},
            ),
          );
      await containerA
          .read(gardenStateProvider.notifier)
          .claimChallenge('ch-visit', 10);

      final xpAfterActions = containerA.read(userXpProvider);
      expect(xpAfterActions.totalXP, 80);
      expect(xpAfterActions.totalXP,
          containerA.read(gardenStateProvider).value!.lifetimeGardenXP);

      // Logout User A -> cloud data preserved, in-memory state cleared
      await containerA.read(authStateProvider.notifier).logout();
      expect(containerA.read(currentUserProvider), isNull);

      // Verify User A cloud data is intact in Firestore
      final priyaGardenSnap =
          await fakeFirestore.doc('users/${userA.id}/digitalGarden/state').get();
      expect(priyaGardenSnap.exists, true);
      expect(priyaGardenSnap.data()?['lifetimeGardenXP'], 80);

      // Switch to distinct Firebase Auth session for User B (Male) on same FakeFirebaseFirestore
      final authB = MockFirebaseAuth(
        mockUser: MockUser(uid: 'uid_karthik_m', email: 'karthik_iso@mindtwin.ai'),
        signedIn: false,
      );
      FirebaseConfig.configureForTesting(auth: authB, firestore: fakeFirestore);

      final containerB = ProviderContainer();
      addTearDown(containerB.dispose);

      await containerB.read(authStateProvider.notifier).register(
            fullName: 'Karthik Male',
            email: 'karthik_iso@mindtwin.ai',
            password: 'Password123!',
            dateOfBirth: DateTime(1998, 9, 18),
            gender: UserGender.male,
            preferredLanguage: 'English',
          );
      final userB = containerB.read(currentUserProvider)!;
      expect(userB.id, isNot(userA.id));
      expect(containerB.read(characterPreferenceProvider),
          CharacterAppearancePreference.male);

      await containerB.read(gardenStateProvider.notifier).loadGarden();
      await containerB.read(activityHistoryProvider.notifier).loadHistory();
      await containerB.read(moodEntriesProvider.notifier).loadMoods();

      // User B starts with 0 XP and zero of User A's moods or mini-games!
      expect(containerB.read(userXpProvider).totalXP, 0);
      expect(containerB.read(moodEntriesProvider), isEmpty);
      expect(containerB.read(activityHistoryProvider).value, isEmpty);

      // Logout User B & re-login User A -> User A's full data restores from Firestore!
      await containerB.read(authStateProvider.notifier).logout();
      FirebaseConfig.configureForTesting(auth: authA, firestore: fakeFirestore);

      final containerA2 = ProviderContainer();
      addTearDown(containerA2.dispose);
      await containerA2
          .read(authStateProvider.notifier)
          .login('priya_iso@mindtwin.ai', 'Password123!');
      await containerA2.read(gardenStateProvider.notifier).loadGarden();
      await containerA2.read(activityHistoryProvider.notifier).loadHistory();
      await containerA2.read(moodEntriesProvider.notifier).loadMoods();

      expect(containerA2.read(currentUserProvider)?.gender, UserGender.female);
      expect(containerA2.read(characterPreferenceProvider),
          CharacterAppearancePreference.female);
      expect(containerA2.read(userXpProvider).totalXP, 80);
      expect(containerA2.read(moodEntriesProvider).length, 1);
      expect(containerA2.read(activityHistoryProvider).value?.length, 1);
    });

    test('Multi-user email switching restores isolated Female vs Male accounts in local persistence mode', () async {
      FirebaseConfig.resetForTesting();
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // User 1 registers & waters a plant (+10 XP)
      await container.read(authStateProvider.notifier).register(
            fullName: 'Meera Local',
            email: 'meera.local@mindtwin.ai',
            password: 'Password123!',
            dateOfBirth: DateTime(2001, 6, 1),
            gender: UserGender.female,
            preferredLanguage: 'English',
          );
      await container.read(gardenStateProvider.notifier).loadGarden();
      await container
          .read(gardenStateProvider.notifier)
          .waterPlant('plant-default-3');
      expect(container.read(userXpProvider).totalXP, 10);
      await container.read(authStateProvider.notifier).logout();

      // User 2 registers & has 0 XP
      await container.read(authStateProvider.notifier).register(
            fullName: 'Vikram Local',
            email: 'vikram.local@mindtwin.ai',
            password: 'Password123!',
            dateOfBirth: DateTime(1999, 11, 4),
            gender: UserGender.male,
            preferredLanguage: 'English',
          );
      await container.read(gardenStateProvider.notifier).loadGarden();
      await Future<void>.delayed(Duration.zero);
      expect(container.read(currentUserProvider)?.gender, UserGender.male);
      expect(container.read(userXpProvider).totalXP, 0);
      await container.read(authStateProvider.notifier).logout();

      // Re-login User 1 on same container -> Meera's Female Twin + 10 XP restored
      await container
          .read(authStateProvider.notifier)
          .login('meera.local@mindtwin.ai', 'Password123!');
      await container.read(gardenStateProvider.notifier).loadGarden();
      await Future<void>.delayed(Duration.zero);
      expect(container.read(currentUserProvider)?.gender, UserGender.female);
      expect(container.read(userXpProvider).totalXP, 10);
    });

    testWidgets('HomeDashboardScreen displays XP prominently, user age, avatar, scores & isolates Female vs Male users', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final femaleUser = UserModel(
        id: 'ui_female_uid',
        email: 'kavya@mindtwin.ai',
        fullName: 'Kavya Devi',
        dateOfBirth: DateTime(2002, 5, 10),
        gender: UserGender.female,
        createdAt: DateTime(2026, 1, 1),
      );

      await FirestoreService.saveGardenState('ui_female_uid', {
        ...DigitalGardenState.defaultState(ownerUid: 'ui_female_uid').toMap(),
        'lifetimeGardenXP': 175,
        'dailyXpEarned': 60,
        'dailyXpDate': DateTime.now().toIso8601String().substring(0, 10),
      });
      await FirestoreService.saveActivityCompletion('ui_female_uid', {
        'id': 'act_ui_1',
        'activityId': 'memory-match',
        'activityTitle': 'Memory Match',
        'completedAt': DateTime.now().toIso8601String(),
        'durationSeconds': 75,
        'contextSnapshot': {'score': 88, 'maxScore': 100},
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider
                .overrideWith((ref) => _StaticAuthController(ref, femaleUser)),
          ],
          child: const MaterialApp(home: HomeDashboardScreen()),
        ),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Prominent XP, level, next-level XP, user age, female twin avatar, mini-game score
      expect(find.byKey(const Key('dashboard_xp_badge')), findsOneWidget);
      expect(find.text('✨ 175 XP'), findsWidgets);
      expect(find.textContaining('Level 2 • Self-Aware Seeker'), findsOneWidget);
      expect(find.textContaining('225 XP to Level 3'), findsOneWidget);
      expect(find.textContaining('Kavya'), findsWidgets);
      expect(find.textContaining('Age ${femaleUser.age}'), findsOneWidget);
      expect(find.text('Score 88/100'), findsOneWidget);

      // No gender-switch pills inside DigitalTwinAvatarCard; locked female identity shown
      expect(
        find.descendant(
          of: find.byType(DigitalTwinAvatarCard),
          matching: find.text('Neutral'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(DigitalTwinAvatarCard),
          matching: find.text('Female Digital Twin Avatar • ✨ 175 XP'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ProfileScreen & DigitalTwinScreen reflect Male avatar consistently without gender editor', (tester) async {
      final maleUser = UserModel(
        id: 'ui_male_uid',
        email: 'arjun@mindtwin.ai',
        fullName: 'Arjun Menon',
        dateOfBirth: DateTime(1999, 8, 20),
        gender: UserGender.male,
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider
                .overrideWith((ref) => _StaticAuthController(ref, maleUser)),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Arjun Menon'), findsOneWidget);
      expect(find.text('Male Digital Twin'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider
                .overrideWith((ref) => _StaticAuthController(ref, maleUser)),
          ],
          child: const MaterialApp(home: DigitalTwinScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text("Arjun Menon's Digital Twin"), findsOneWidget);
      expect(find.textContaining('Male Digital Twin'), findsOneWidget);
      expect(find.byType(Twin3DViewerWidget), findsOneWidget);
      expect(find.byKey(const ValueKey('twin_3d_vm_placeholder_male')), findsOneWidget);
    });
  });
}

class _StaticAuthController extends AuthController {
  _StaticAuthController(Ref ref, UserModel? initial)
      : super(
          ref,
          ref.read(authRepositoryProvider),
          ref.read(demoModeProvider.notifier),
        ) {
    state = AsyncValue.data(initial);
  }

  @override
  Future<void> checkCurrentUser() async {
    // Keep injected test user deterministic without touching SharedPreferences
  }
}
