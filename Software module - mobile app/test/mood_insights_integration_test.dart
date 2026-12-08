import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/insights/domain/mood_analytics_summary.dart';
import 'package:mindtwin_ai/features/insights/presentation/screens/insights_screen.dart';
import 'package:mindtwin_ai/features/insights/presentation/widgets/mood_distribution_chart.dart';
import 'package:mindtwin_ai/features/insights/presentation/widgets/mood_history_timeline.dart';
import 'package:mindtwin_ai/features/insights/presentation/widgets/stress_trend_chart.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/repositories/mood_repository.dart';
import 'package:mindtwin_ai/services/firebase/firebase_config.dart';
import 'package:mindtwin_ai/services/firebase/firestore_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthController extends AuthController {
  _TestAuthController(Ref ref, UserModel? initial)
      : super(
          ref,
          ref.read(authRepositoryProvider),
          ref.read(demoModeProvider.notifier),
        ) {
    state = AsyncValue.data(initial);
  }

  @override
  Future<void> checkCurrentUser() async {
    // Keep injected test user deterministic without clearing test prefs.
  }

  void switchTestUser(UserModel? user) {
    state = AsyncValue.data(user);
    _bumpForTest();
  }

  void _bumpForTest() {
    // Trigger session-scoped providers via read of sessionEpochProvider
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel secureStorageChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  final Map<String, String> secureStore = {};

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async {
      final args = Map<String, dynamic>.from(call.arguments as Map? ?? {});
      final key = args['key'] as String?;
      switch (call.method) {
        case 'read':
          return key != null ? secureStore[key] : null;
        case 'write':
          if (key != null && args['value'] != null) {
            secureStore[key] = args['value'] as String;
          }
          return null;
        case 'delete':
          if (key != null) secureStore.remove(key);
          return null;
        case 'deleteAll':
          secureStore.clear();
          return null;
        case 'readAll':
          return Map<String, String>.from(secureStore);
        default:
          return null;
      }
    });
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    secureStore.clear();
    FirestoreService.simulateCloudOffline = false;
    FirebaseConfig.resetForTesting();
  });

  group('Mood Check-in -> Insights Analytics Integration', () {
    test('3 & 4 & 5 & 6. Distribution counts, percentages, categorical timeline, stress stats & date filters are exact', () {
      final refNow = DateTime(2026, 12, 6, 14, 0);
      final entries = [
        // Last 7 days: 2 Happy (stress 2, 4), 1 Calm (stress 3), 1 Stressed (stress 8) => 4 total
        MoodEntry(
          id: 'm1',
          userId: 'u1',
          mood: 'Happy',
          intensity: 9,
          stressLevel: 2,
          notes: 'Great morning',
          timestamp: DateTime(2026, 12, 6, 9, 0),
        ),
        MoodEntry(
          id: 'm2',
          userId: 'u1',
          mood: 'Happy',
          intensity: 8,
          stressLevel: 4,
          timestamp: DateTime(2026, 12, 4, 11, 0),
        ),
        MoodEntry(
          id: 'm3',
          userId: 'u1',
          mood: 'Calm',
          intensity: 8,
          stressLevel: 3,
          timestamp: DateTime(2026, 12, 2, 18, 0),
        ),
        MoodEntry(
          id: 'm4',
          userId: 'u1',
          mood: 'Stressed',
          intensity: 4,
          stressLevel: 8,
          timestamp: DateTime(2026, 12, 1, 15, 0),
        ),
        // 15 days ago (only in 30d & All time)
        MoodEntry(
          id: 'm5',
          userId: 'u1',
          mood: 'Anxious',
          intensity: 4,
          stressLevel: 9,
          timestamp: DateTime(2026, 11, 20, 10, 0),
        ),
        // 45 days ago (only in All time)
        MoodEntry(
          id: 'm6',
          userId: 'u1',
          mood: 'Sad',
          intensity: 3,
          stressLevel: 7,
          timestamp: DateTime(2026, 10, 15, 20, 0),
        ),
      ];

      final last7 = MoodAnalyticsSummary.fromEntries(
        entries,
        range: MoodAnalyticsRange.last7Days,
        referenceNow: refNow,
      );
      expect(last7.filteredEntries.length, 4);
      final happy7 = last7.distribution.firstWhere((d) => d.meta.name == 'Happy');
      final calm7 = last7.distribution.firstWhere((d) => d.meta.name == 'Calm');
      final stressed7 =
          last7.distribution.firstWhere((d) => d.meta.name == 'Stressed');
      final sad7 = last7.distribution.firstWhere((d) => d.meta.name == 'Sad');
      expect(happy7.count, 2);
      expect(happy7.percentage, closeTo(50.0, 0.01));
      expect(calm7.count, 1);
      expect(calm7.percentage, closeTo(25.0, 0.01));
      expect(stressed7.count, 1);
      expect(stressed7.percentage, closeTo(25.0, 0.01));
      expect(sad7.count, 0);
      expect(last7.averageStress, closeTo((2 + 4 + 3 + 8) / 4, 0.01));
      expect(last7.highestStress, 8);
      expect(last7.lowestStress, 2);
      // 7 calendar days with only 4 recorded days (no fabricated missing records)
      expect(last7.timelineDays.length, 7);
      expect(last7.timelineDays.where((d) => d.hasEntries).length, 4);

      final last30 = MoodAnalyticsSummary.fromEntries(
        entries,
        range: MoodAnalyticsRange.last30Days,
        referenceNow: refNow,
      );
      expect(last30.filteredEntries.length, 5);
      expect(last30.highestStress, 9);
      expect(last30.lowestStress, 2);

      final allTime = MoodAnalyticsSummary.fromEntries(
        entries,
        range: MoodAnalyticsRange.allTime,
        referenceNow: refNow,
      );
      expect(allTime.filteredEntries.length, 6);
      expect(allTime.distribution.firstWhere((d) => d.meta.name == 'Sad').count, 1);
      expect(
        allTime.distribution.firstWhere((d) => d.meta.name == 'Happy').percentage,
        closeTo(33.33, 0.05),
      );
    });

    testWidgets('1 & 2 & 7. Existing historical + live new check-in immediately update Insights graphs without restart', (tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'uid_insights_live', email: 'live@mindtwin.ai'),
        signedIn: true,
      );
      FirebaseConfig.configureForTesting(auth: auth, firestore: fakeFirestore);

      final user = UserModel(
        id: 'uid_insights_live',
        email: 'live@mindtwin.ai',
        fullName: 'Maya Live',
        dateOfBirth: DateTime(2000, 3, 12),
        gender: UserGender.female,
        createdAt: DateTime(2026, 1, 1),
      );

      // Seed 1 historical check-in before opening Insights
      final historical = MoodEntry(
        id: 'hist_1',
        userId: user.id,
        mood: 'Calm',
        intensity: 8,
        stressLevel: 3,
        notes: 'Morning walk',
        timestamp: DateTime.now().subtract(const Duration(days: 2)),
      );
      await FirestoreService.saveMoodEntry(user.id, historical);

      late WidgetRef capturedRef;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider
                .overrideWith((ref) => _TestAuthController(ref, user)),
          ],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) {
                capturedRef = ref;
                return const InsightsScreen();
              },
            ),
          ),
        ),
      );

      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Historical check-in renders cleanly in Insights
      expect(find.byKey(const Key('mood_analytics_section')), findsOneWidget);
      expect(find.byType(MoodDistributionChartCard), findsOneWidget);
      expect(find.byType(MoodHistoryTimelineCard), findsOneWidget);
      expect(find.byType(StressTrendChartCard), findsOneWidget);
      expect(find.text('1 check-in • Last 7 days'), findsOneWidget);
      expect(find.text('1 (100%)'), findsOneWidget);

      // Submit a brand new mood check-in live (simulating Home check-in save)
      await capturedRef.read(moodEntriesProvider.notifier).addMood(
            mood: 'Stressed',
            stressLevel: 8,
            notes: 'Sprint deadline',
            tags: const ['Rushed'],
          );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Insights updates immediately without restart: 2 check-ins (50% Calm, 50% Stressed) + Stress stats
      expect(find.text('2 check-ins • Last 7 days'), findsOneWidget);
      expect(find.text('1 (50%)'), findsNWidgets(2));
      expect(find.text('5.5/10'), findsOneWidget); // Avg (3 + 8) / 2
      expect(find.text('8/10'), findsOneWidget); // Highest
      expect(find.text('3/10'), findsOneWidget); // Lowest

      // Also verify filtering to Last 30 days & All time keeps updating cleanly
      await tester.tap(find.byKey(const Key('mood_filter_last30Days')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('2 check-ins • Last 30 days'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mood_filter_allTime')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('2 check-ins • All time'), findsOneWidget);
    });

    test('8. Offline check-ins queue idempotently and synchronize to Firestore when connectivity returns without duplicates', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'uid_offline_insights', email: 'off@mindtwin.ai'),
        signedIn: true,
      );
      FirebaseConfig.configureForTesting(auth: auth, firestore: fakeFirestore);

      // Go offline and submit mood check-in via MoodController
      FirestoreService.simulateCloudOffline = true;
      final ctrl = MoodController(
        MoodRepository(),
        'uid_offline_insights',
      );
      addTearDown(ctrl.dispose);
      await ctrl.addMood(
        mood: 'Anxious',
        stressLevel: 7,
        notes: 'Offline subway entry',
      );

      expect(ctrl.state.length, 1);
      expect(await FirestoreService.getPendingSyncCount('uid_offline_insights'), 1);

      // Cloud has 0 docs while offline
      final beforeSnap = await fakeFirestore
          .collection('users/uid_offline_insights/moodCheckIns')
          .get();
      expect(beforeSnap.docs.length, 0);

      // Restore connectivity and flush/reload
      FirestoreService.simulateCloudOffline = false;
      final synced = await FirestoreService.flushPendingSync('uid_offline_insights');
      expect(synced, 1);
      expect(await FirestoreService.getPendingSyncCount('uid_offline_insights'), 0);

      await ctrl.loadMoods();
      expect(ctrl.state.length, 1);
      expect(ctrl.state.first.mood, 'Anxious');
      expect(ctrl.state.first.stressLevel, 7);

      final afterSnap = await fakeFirestore
          .collection('users/uid_offline_insights/moodCheckIns')
          .get();
      expect(afterSnap.docs.length, 1);
    });

    testWidgets('9 & 10. Multiple users stay isolated and empty mood history shows friendly empty state', (tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      final authA = MockFirebaseAuth(
        mockUser: MockUser(uid: 'uid_user_alpha', email: 'alpha@mindtwin.ai'),
        signedIn: true,
      );
      FirebaseConfig.configureForTesting(auth: authA, firestore: fakeFirestore);

      final userAlpha = UserModel(
        id: 'uid_user_alpha',
        email: 'alpha@mindtwin.ai',
        fullName: 'Alpha User',
        dateOfBirth: DateTime(1998, 4, 10),
        gender: UserGender.male,
        createdAt: DateTime(2026, 1, 1),
      );
      final userBeta = UserModel(
        id: 'uid_user_beta',
        email: 'beta@mindtwin.ai',
        fullName: 'Beta User',
        dateOfBirth: DateTime(1999, 6, 15),
        gender: UserGender.female,
        createdAt: DateTime(2026, 1, 1),
      );

      // Seed entry ONLY for Alpha
      await FirestoreService.saveMoodEntry(
        userAlpha.id,
        MoodEntry(
          id: 'alpha_1',
          userId: userAlpha.id,
          mood: 'Happy',
          intensity: 9,
          stressLevel: 2,
          timestamp: DateTime.now(),
        ),
      );

      // Verify Alpha sees their check-in
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider
                .overrideWith((ref) => _TestAuthController(ref, userAlpha)),
          ],
          child: const MaterialApp(home: InsightsScreen()),
        ),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('1 check-in • Last 7 days'), findsOneWidget);
      expect(find.byKey(const Key('mood_analytics_empty_state')), findsNothing);

      // Switch to Beta (who has 0 records) -> Beta sees 0 check-ins & friendly empty state (zero leakage!)
      final authB = MockFirebaseAuth(
        mockUser: MockUser(uid: 'uid_user_beta', email: 'beta@mindtwin.ai'),
        signedIn: true,
      );
      FirebaseConfig.configureForTesting(auth: authB, firestore: fakeFirestore);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('beta_scope'),
          overrides: [
            authStateProvider
                .overrideWith((ref) => _TestAuthController(ref, userBeta)),
          ],
          child: const MaterialApp(home: InsightsScreen()),
        ),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('0 check-ins • Last 7 days'), findsOneWidget);
      expect(find.byKey(const Key('mood_analytics_empty_state')), findsOneWidget);
      expect(find.text('No mood check-ins recorded yet'), findsOneWidget);
      expect(find.byType(MoodDistributionChartCard), findsNothing);
      expect(find.byType(MoodHistoryTimelineCard), findsNothing);
      expect(find.byType(StressTrendChartCard), findsNothing);
    });
  });
}
