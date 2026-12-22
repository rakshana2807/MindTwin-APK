import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mindtwin_ai/features/authentication/domain/age_category.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/child_dashboard/domain/child_dashboard_providers.dart';
import 'package:mindtwin_ai/features/home/presentation/screens/home_dashboard_screen.dart';
import 'package:mindtwin_ai/features/home/presentation/screens/senior_home_screen.dart';
import 'package:mindtwin_ai/features/senior_dashboard/domain/senior_family_provider.dart';
import 'package:mindtwin_ai/features/senior_dashboard/presentation/screens/senior_activities_screen.dart';
import 'package:mindtwin_ai/features/senior_dashboard/presentation/screens/senior_garden_screen.dart';
import 'package:mindtwin_ai/features/senior_dashboard/presentation/screens/senior_insights_reports_screen.dart';
import 'package:mindtwin_ai/features/senior_dashboard/presentation/screens/senior_mindy_voice_screen.dart';
import 'package:mindtwin_ai/features/senior_dashboard/presentation/screens/senior_mood_checkin_screen.dart';
import 'package:mindtwin_ai/features/senior_dashboard/presentation/screens/senior_more_screens.dart';
import 'package:mindtwin_ai/features/senior_dashboard/presentation/screens/senior_video_checkin_screen.dart';
import 'package:mindtwin_ai/features/senior_dashboard/presentation/theme/senior_colors.dart';
import 'package:mindtwin_ai/features/senior_dashboard/presentation/theme/senior_theme.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';

class _SeniorTestAuthNotifier extends AuthController {
  _SeniorTestAuthNotifier(Ref ref, UserModel? initialUser)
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
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  UserModel makeSenior({String name = 'Lakshmi Devi', int age = 64}) => UserModel(
        id: 'senior_test_$age',
        email: 'lakshmi@mindtwin.ai',
        fullName: name,
        age: age,
        dateOfBirth: DateTime(2026 - age, 3, 15),
        gender: UserGender.female,
        isDemoMode: true,
        createdAt: DateTime(2025, 1, 1),
      );

  group('Senior Dashboard — Concept 07 Warm Sunrise', () {
    test('1. Age > 45 resolves to AgeCategory.senior and activates SeniorTheme',
        () {
      expect(SeniorTheme.themeData.scaffoldBackgroundColor, SeniorColors.mainBg);
      final senior = makeSenior(age: 64);
      expect(resolveAgeCategory(senior, now: DateTime(2026, 12, 22)),
          AgeCategory.senior);

      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWithValue(senior),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(isSeniorDashboardActiveProvider), isTrue);
      expect(container.read(isChildDashboardActiveProvider), isFalse);
    });

    testWidgets('2. SeniorHomeScreen matches Concept 07 Warm Sunrise layout',
        (tester) async {
      final senior = makeSenior();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _SeniorTestAuthNotifier(ref, senior),
            ),
          ],
          child: MaterialApp(
            theme: SeniorTheme.themeData,
            home: const HomeDashboardScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(SeniorHomeScreen), findsOneWidget);
      expect(find.text('Concept 07 · Warm Sunrise'), findsOneWidget);
      expect(find.text('Rise & Shine, Lakshmi ☀️'), findsOneWidget);
      expect(find.text('Talk to Mindy'), findsOneWidget);
      expect(find.text('Video Check-in'), findsOneWidget);
      expect(find.text('Meditation'), findsOneWidget);
      expect(find.text('Activities'), findsOneWidget);
      expect(find.text('Garden'), findsOneWidget);
      expect(find.text('Insights'), findsOneWidget);
      expect(find.text('Sensors'), findsOneWidget);
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('My Support — Family Contacts'), findsOneWidget);
    });

    testWidgets('3. SeniorMoodCheckinScreen saves mood to moodEntriesProvider',
        (tester) async {
      final senior = makeSenior();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _SeniorTestAuthNotifier(ref, senior),
            ),
          ],
          child: MaterialApp(
            theme: SeniorTheme.themeData,
            home: const SeniorMoodCheckinScreen(),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('senior_mood_Peaceful')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('senior_save_mood_btn')));
      await tester.tap(find.byKey(const Key('senior_save_mood_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Check-in Saved!'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SeniorMoodCheckinScreen)),
      );
      expect(
        container.read(moodEntriesProvider).any((m) => m.mood == 'Peaceful'),
        isTrue,
      );
    });

    testWidgets('4. SeniorFamilySupportScreen adds family contact with no medical contacts',
        (tester) async {
      final senior = makeSenior();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => _SeniorTestAuthNotifier(ref, senior),
            ),
          ],
          child: MaterialApp(
            theme: SeniorTheme.themeData,
            home: const SeniorFamilySupportScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('My Support — Family'), findsOneWidget);
      expect(find.textContaining('Doctor'), findsNothing);
      expect(find.textContaining('Hospital'), findsNothing);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SeniorFamilySupportScreen)),
      );
      await container.read(seniorFamilyContactsProvider.notifier).addContact(
            name: 'Ananya',
            relationship: 'Daughter',
            phoneNumber: '9876543210',
          );
      await tester.pump();
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('Call Ananya'), findsOneWidget);
    });

    testWidgets('5. All Senior screens render with Warm Sunrise #FFF9F2 background',
        (tester) async {
      final senior = makeSenior();
      for (final screen in const <Widget>[
        SeniorMindyVoiceScreen(),
        SeniorVideoCheckinScreen(),
        SeniorGardenScreen(),
        SeniorActivitiesScreen(),
        SeniorMeditationScreen(),
        SeniorInsightsScreen(),
        SeniorReportsScreen(),
        SeniorMoodHistoryScreen(),
        SeniorDigitalTwinScreen(),
        SeniorSensorsScreen(),
        SeniorNotificationsScreen(),
        SeniorProfileScreen(),
        SeniorEditProfileScreen(),
        SeniorLanguageScreen(),
        SeniorVideoHistoryScreen(),
      ]) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('senior_screen_${screen.runtimeType}'),
            overrides: [
              authStateProvider.overrideWith(
                (ref) => _SeniorTestAuthNotifier(ref, senior),
              ),
            ],
            child: MaterialApp(
              theme: SeniorTheme.themeData,
              home: screen,
            ),
          ),
        );
        await tester.pump();
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(scaffold.backgroundColor, SeniorColors.mainBg);
      }
    });
  });
}
