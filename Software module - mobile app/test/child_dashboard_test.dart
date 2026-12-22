import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mindtwin_ai/core/errors/failures.dart';
import 'package:mindtwin_ai/core/utils/validators.dart';
import 'package:mindtwin_ai/features/authentication/domain/age_category.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/authentication/presentation/screens/age_eligibility_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/domain/child_dashboard_providers.dart';
import 'package:mindtwin_ai/features/child_dashboard/domain/child_l10n.dart';
import 'package:mindtwin_ai/features/child_dashboard/domain/parent_contact_model.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_activities_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_extra_screens.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_garden_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_home_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_insights_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_mindy_chat_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_mood_checkin_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_my_parents_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_profile_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_subpages.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/screens/child_video_checkin_screen.dart';
import 'package:mindtwin_ai/features/child_dashboard/presentation/theme/child_clay_theme.dart';
import 'package:mindtwin_ai/features/home/presentation/screens/home_dashboard_screen.dart';
import 'package:mindtwin_ai/features/home/presentation/screens/senior_home_screen.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/services/firebase/firebase_auth_service.dart';
import 'package:mindtwin_ai/services/firebase/firebase_config.dart';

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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  UserModel makeUser({required int age, DateTime? dob}) => UserModel(
        id: 'test_user_$age',
        email: 'user$age@mindtwin.ai',
        fullName: 'Leo Star',
        age: age,
        dateOfBirth: dob,
        gender: UserGender.male,
        isDemoMode: true,
        createdAt: DateTime(2025, 1, 1),
      );

  group('Child Dashboard Integration', () {
    test('1. Age-adaptive routing boundary check: 5, 6, 14, 15, 45, 46 & future DOB',
        () {
      final refNow = DateTime(2026, 6, 15);
      DateTime dobForAge(int years) => DateTime(refNow.year - years, 1, 1);

      expect(resolveAgeCategory(makeUser(age: 5, dob: dobForAge(5)), now: refNow),
          AgeCategory.ineligible);
      expect(resolveAgeCategory(makeUser(age: 6, dob: dobForAge(6)), now: refNow),
          AgeCategory.child);
      expect(resolveAgeCategory(makeUser(age: 14, dob: dobForAge(14)), now: refNow),
          AgeCategory.child);
      expect(resolveAgeCategory(makeUser(age: 15, dob: dobForAge(15)), now: refNow),
          AgeCategory.adult);
      expect(resolveAgeCategory(makeUser(age: 45, dob: dobForAge(45)), now: refNow),
          AgeCategory.adult);
      expect(resolveAgeCategory(makeUser(age: 46, dob: dobForAge(46)), now: refNow),
          AgeCategory.senior);

      // Invalid future DOB safely maps to ineligible
      expect(
        resolveAgeCategory(
          makeUser(age: 20, dob: DateTime(2030, 1, 1)),
          now: refNow,
        ),
        AgeCategory.ineligible,
      );

      // Example DOB: 30 Nov 2015 -> age 11 in Dec 2026 -> valid & Child Dashboard
      final dob2015 = DateTime(2015, 11, 30);
      final dec2026 = DateTime(2026, 12, 22);
      expect(Validators.validateDateOfBirth(dob2015, now: dec2026), isNull);
      expect(
        resolveAgeCategory(makeUser(age: 11, dob: dob2015), now: dec2026),
        AgeCategory.child,
      );

      // Validators accept 5..120 and reject future or > 120
      expect(Validators.validateDateOfBirth(dobForAge(5), now: refNow), isNull);
      expect(Validators.validateDateOfBirth(dobForAge(6), now: refNow), isNull);
      expect(Validators.validateDateOfBirth(dobForAge(14), now: refNow), isNull);
      expect(Validators.validateDateOfBirth(dobForAge(15), now: refNow), isNull);
      expect(Validators.validateDateOfBirth(dobForAge(45), now: refNow), isNull);
      expect(Validators.validateDateOfBirth(dobForAge(46), now: refNow), isNull);
      expect(Validators.validateDateOfBirth(DateTime(2030, 1, 1), now: refNow),
          isNotNull);
      expect(Validators.validateDateOfBirth(DateTime(1890, 1, 1), now: refNow),
          isNotNull);

      // Recalculates when profile DOB changes
      final userProvider = StateProvider<UserModel?>(
        (ref) => makeUser(age: 10, dob: dobForAge(10)),
      );
      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWith((ref) => ref.watch(userProvider)),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(userAgeCategoryProvider), AgeCategory.child);
      container.read(userProvider.notifier).state =
          makeUser(age: 50, dob: dobForAge(50));
      expect(container.read(userAgeCategoryProvider), AgeCategory.senior);
    });

    test('2. Language localization supports English, Tamil, and Tanglish', () {
      const en = ChildL10n('English');
      const ta = ChildL10n('Tamil');
      const tanglish = ChildL10n('Tanglish');

      expect(en.myParents, 'My Parents');
      expect(ta.myParents, 'என் பெற்றோர்');
      expect(tanglish.myParents, 'En Parents');
      expect(ta.navHome, 'முகப்பு');
    });

    testWidgets('3. ChildHomeScreen renders hero, quick moods, adventure & explore grid',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(makeUser(age: 10)),
          ],
          child: const MaterialApp(
            home: ChildHomeScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Hey, Leo! 👋'), findsOneWidget);
      expect(find.text('How are you feeling today?'), findsOneWidget);
      expect(find.text('Pick Your Mood'), findsOneWidget);
      expect(find.text("Today's Adventure"), findsOneWidget);
      expect(find.text('Explore MindTwin'), findsOneWidget);
    });

    testWidgets('4. ChildMyParentsScreen adds and displays parent contact with no medical contacts',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(makeUser(age: 10)),
          ],
          child: const MaterialApp(
            home: ChildMyParentsScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('My Parents'), findsOneWidget);
      expect(find.text('No parent contacts yet'), findsOneWidget);
      expect(find.textContaining('Doctor'), findsNothing);
      expect(find.textContaining('Hospital'), findsNothing);

      // Add a parent contact via provider
      final element = tester.element(find.byType(ChildMyParentsScreen));
      final container = ProviderScope.containerOf(element);
      await container.read(parentContactsProvider.notifier).addContact(
            name: 'Priya',
            relationship: 'Mom',
            phoneNumber: '9876543210',
          );
      await tester.pump();

      expect(find.text('Priya'), findsOneWidget);
      expect(find.text('Call Mom'), findsOneWidget);
    });

    testWidgets('5. Child sub-screens render cleanly', (tester) async {
      final scope = ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(makeUser(age: 10)),
        ],
        child: const MaterialApp(home: ChildProfileScreen()),
      );
      await tester.pumpWidget(scope);
      await tester.pump();
      expect(find.text('Leo Star'), findsOneWidget);
      expect(find.text('My Parents'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(makeUser(age: 10)),
          ],
          child: const MaterialApp(home: ChildAchievementsScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('My Badges'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(makeUser(age: 10)),
          ],
          child: const MaterialApp(home: ChildLanguageScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('தமிழ் (Tamil)'), findsOneWidget);
      expect(find.text('Tanglish'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(makeUser(age: 10)),
          ],
          child: const MaterialApp(home: ChildMeditationScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Calm & Breathe'), findsOneWidget);
    });

    testWidgets('6. Boundary routing renders AgeEligibility (5), Child (6,14), Adult (15,45), Senior (46)',
        (tester) async {
      // Age 5 -> AgeEligibilityScreen
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_age_5'),
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _TestAuthNotifier(ref, makeUser(age: 5)),
            ),
          ],
          child: const MaterialApp(home: HomeDashboardScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(AgeEligibilityScreen), findsOneWidget);

      // Age 6 -> ChildHomeScreen
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_age_6'),
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _TestAuthNotifier(ref, makeUser(age: 6)),
            ),
          ],
          child: const MaterialApp(home: HomeDashboardScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(ChildHomeScreen), findsOneWidget);

      // Age 14 -> ChildHomeScreen
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_age_14'),
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _TestAuthNotifier(ref, makeUser(age: 14)),
            ),
          ],
          child: const MaterialApp(home: HomeDashboardScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(ChildHomeScreen), findsOneWidget);

      // Age 15 -> Adult HomeDashboardScreen (neither Child nor Senior)
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_age_15'),
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _TestAuthNotifier(ref, makeUser(age: 15)),
            ),
          ],
          child: const MaterialApp(home: HomeDashboardScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(ChildHomeScreen), findsNothing);
      expect(find.byType(SeniorHomeScreen), findsNothing);
      expect(find.byType(AgeEligibilityScreen), findsNothing);

      // Age 45 -> Adult HomeDashboardScreen
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_age_45'),
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _TestAuthNotifier(ref, makeUser(age: 45)),
            ),
          ],
          child: const MaterialApp(home: HomeDashboardScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(ChildHomeScreen), findsNothing);
      expect(find.byType(SeniorHomeScreen), findsNothing);

      // Age 46 -> SeniorHomeScreen
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_age_46'),
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _TestAuthNotifier(ref, makeUser(age: 46)),
            ),
          ],
          child: const MaterialApp(home: HomeDashboardScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(SeniorHomeScreen), findsOneWidget);
      expect(find.text('Senior Wellness Sanctuary'), findsOneWidget);
    });

    test('7. Real FirebaseAuthService registration succeeds for 30 Nov 2015, 2012, 2011, 1981, 1980 & stores ageCategory',
        () async {
      final cases = [
        (dob: DateTime(2015, 11, 30), expectedCat: AgeCategory.child, email: 'child11@mindtwin.ai'),
        (dob: DateTime(2012, 11, 30), expectedCat: AgeCategory.child, email: 'child14@mindtwin.ai'),
        (dob: DateTime(2011, 11, 30), expectedCat: AgeCategory.adult, email: 'adult15@mindtwin.ai'),
        (dob: DateTime(1981, 11, 30), expectedCat: AgeCategory.adult, email: 'adult45@mindtwin.ai'),
        (dob: DateTime(1980, 11, 30), expectedCat: AgeCategory.senior, email: 'senior46@mindtwin.ai'),
      ];

      for (final c in cases) {
        final fakeFirestore = FakeFirebaseFirestore();
        final mockAuth = MockFirebaseAuth();
        FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);
        final authService = FirebaseAuthService(firebaseAuth: mockAuth);

        final user = await authService.register(
          fullName: 'Test Explorer',
          email: c.email,
          password: 'Password123!',
          dateOfBirth: c.dob,
          gender: UserGender.female,
          preferredLanguage: 'English',
        );
        expect(resolveAgeCategory(user), c.expectedCat);
        expect(user.toMap()['ageCategory'], c.expectedCat.name);
      }

      // Future DOB throws AuthFailure
      final fakeFirestore = FakeFirebaseFirestore();
      final mockAuth = MockFirebaseAuth();
      FirebaseConfig.configureForTesting(auth: mockAuth, firestore: fakeFirestore);
      final authService = FirebaseAuthService(firebaseAuth: mockAuth);
      expect(
        () => authService.register(
          fullName: 'Future User',
          email: 'future@mindtwin.ai',
          password: 'Password123!',
          dateOfBirth: DateTime(2030, 1, 1),
          gender: UserGender.male,
          preferredLanguage: 'English',
        ),
        throwsA(isA<AuthFailure>()),
      );
    });

    testWidgets('8. ChildMoodCheckinScreen saves mood to moodEntriesProvider and updates history',
        (tester) async {
      final user = makeUser(age: 11, dob: DateTime(2015, 11, 30));
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('child_mood_flow'),
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _TestAuthNotifier(ref, user),
            ),
          ],
          child: const MaterialApp(home: ChildMoodCheckinScreen()),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('child_mood_option_Happy')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('child_mood_note_field')),
        'Played with friends!',
      );
      await tester.ensureVisible(find.byKey(const Key('child_save_mood_btn')));
      await tester.tap(find.byKey(const Key('child_save_mood_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('child_mood_saved_card')), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ChildMoodCheckinScreen)),
      );
      final savedMoods = container.read(moodEntriesProvider);
      expect(savedMoods.any((m) => m.mood == 'Happy' && (m.notes ?? '').contains('Played with friends!')), isTrue);
    });

    testWidgets('9. All Child screens render with Dark Purple Neon Claymorphism theme',
        (tester) async {
      expect(ChildTheme.themeData.scaffoldBackgroundColor,
          ChildClayColors.primaryBg);
      final user = makeUser(age: 10);
      for (final screen in const <Widget>[
        ChildMindyChatScreen(),
        ChildDigitalGardenScreen(),
        ChildActivitiesScreen(),
        ChildInsightsScreen(),
        ChildVideoCheckinScreen(),
        ChildDigitalTwinScreen(),
        ChildEditProfileScreen(),
        ChildVideoHistoryScreen(),
      ]) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('child_screen_${screen.runtimeType}'),
            overrides: [
              authStateProvider.overrideWith(
                (ref) => _TestAuthNotifier(ref, user),
              ),
            ],
            child: MaterialApp(
              theme: ChildTheme.themeData,
              home: screen,
            ),
          ),
        );
        await tester.pump();
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(
          scaffold.backgroundColor ?? ChildTheme.themeData.scaffoldBackgroundColor,
          ChildClayColors.primaryBg,
        );
      }
    });
  });
}
