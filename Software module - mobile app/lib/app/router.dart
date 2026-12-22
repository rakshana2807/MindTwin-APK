import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/authentication/domain/age_category.dart';
import '../features/authentication/domain/user_model.dart';
import '../providers/app_providers.dart';
import '../features/authentication/presentation/screens/age_eligibility_screen.dart';
import '../features/authentication/presentation/screens/complete_profile_screen.dart';
import '../features/authentication/presentation/screens/forgot_password_screen.dart';
import '../features/authentication/presentation/screens/login_screen.dart';
import '../features/authentication/presentation/screens/register_screen.dart';
import '../features/authentication/presentation/screens/splash_screen.dart';
import '../features/authentication/presentation/screens/welcome_screen.dart';
import '../features/digital_twin/presentation/screens/digital_twin_screen.dart';
import '../features/garden/presentation/screens/debug_garden_web_preview.dart';
import '../features/garden/presentation/screens/digital_garden_screen.dart';
import '../features/activities/presentation/screens/activities_hub_screen.dart';
import '../features/activities/presentation/screens/journals_list_screen.dart';
import '../features/activities/presentation/screens/reframes_list_screen.dart';
import '../features/home/presentation/screens/home_dashboard_screen.dart';
import '../features/home/presentation/screens/main_shell_screen.dart';
import '../features/insights/presentation/screens/insights_screen.dart';
import '../features/mindy_chat/presentation/screens/mindy_chat_screen.dart';
import '../features/mood_tracking/presentation/screens/mood_checkin_screen.dart';
import '../features/mood_tracking/presentation/screens/mood_history_screen.dart';
import '../features/profile/presentation/screens/edit_profile_screen.dart';
import '../features/profile/presentation/screens/profile_screen.dart';
import '../features/video_checkins/presentation/screens/video_checkin_detail_screen.dart';
import '../features/video_checkins/presentation/screens/video_checkin_history_screen.dart';
import '../features/video_checkins/presentation/screens/video_checkin_screen.dart';
import '../features/wearable/presentation/screens/wearable_scan_screen.dart';
import '../features/child_dashboard/domain/child_dashboard_providers.dart';
import '../features/child_dashboard/presentation/screens/child_activities_screen.dart';
import '../features/child_dashboard/presentation/screens/child_extra_screens.dart';
import '../features/child_dashboard/presentation/screens/child_garden_screen.dart';
import '../features/child_dashboard/presentation/screens/child_insights_screen.dart';
import '../features/child_dashboard/presentation/screens/child_mindy_chat_screen.dart';
import '../features/child_dashboard/presentation/screens/child_mood_checkin_screen.dart';
import '../features/child_dashboard/presentation/screens/child_my_parents_screen.dart';
import '../features/child_dashboard/presentation/screens/child_subpages.dart';
import '../features/child_dashboard/presentation/screens/child_video_checkin_screen.dart';
import '../features/senior_dashboard/presentation/screens/senior_activities_screen.dart';
import '../features/senior_dashboard/presentation/screens/senior_garden_screen.dart';
import '../features/senior_dashboard/presentation/screens/senior_insights_reports_screen.dart';
import '../features/senior_dashboard/presentation/screens/senior_mindy_voice_screen.dart';
import '../features/senior_dashboard/presentation/screens/senior_mood_checkin_screen.dart';
import '../features/senior_dashboard/presentation/screens/senior_more_screens.dart';
import '../features/senior_dashboard/presentation/screens/senior_video_checkin_screen.dart';

class _RouterAuthNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

class _AgeAwareRoute extends ConsumerWidget {
  final WidgetBuilder childBuilder;
  final WidgetBuilder seniorBuilder;
  final WidgetBuilder standardBuilder;

  const _AgeAwareRoute({
    required this.childBuilder,
    required this.seniorBuilder,
    required this.standardBuilder,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref.watch(userAgeCategoryProvider);
    if (category == AgeCategory.child) return childBuilder(context);
    if (category == AgeCategory.senior) return seniorBuilder(context);
    return standardBuilder(context);
  }
}

const Set<String> _publicAuthRoutes = {
  '/splash',
  '/welcome',
  '/login',
  '/register',
  '/forgot-password',
};

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterAuthNotifier();
  ref.listen<AsyncValue<UserModel?>>(authStateProvider, (_, __) {
    refreshNotifier.refresh();
  });
  final router = createAppRouter(
    refreshListenable: refreshNotifier,
    readAuthState: () => ref.read(authStateProvider),
  );
  ref.onDispose(() {
    router.dispose();
    refreshNotifier.dispose();
  });
  return router;
});

GoRouter createAppRouter({
  Listenable? refreshListenable,
  AsyncValue<UserModel?> Function()? readAuthState,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final shellNavigatorHome =
      GlobalKey<NavigatorState>(debugLabel: 'shellHome');
  final shellNavigatorMindy =
      GlobalKey<NavigatorState>(debugLabel: 'shellMindy');
  final shellNavigatorGarden =
      GlobalKey<NavigatorState>(debugLabel: 'shellGarden');
  final shellNavigatorActivities =
      GlobalKey<NavigatorState>(debugLabel: 'shellActivities');
  final shellNavigatorWearable =
      GlobalKey<NavigatorState>(debugLabel: 'shellWearable');
  final shellNavigatorInsights =
      GlobalKey<NavigatorState>(debugLabel: 'shellInsights');
  final shellNavigatorProfile =
      GlobalKey<NavigatorState>(debugLabel: 'shellProfile');
  String? pendingDeepLink;
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refreshListenable,
    redirect: readAuthState == null
        ? null
        : (context, state) {
            final loc = state.matchedLocation;
            if (kDebugMode && kIsWeb && loc == '/garden-preview') {
              return null;
            }
            final authState = readAuthState();

            if (authState.isLoading || authState.hasError) {
              if (!_publicAuthRoutes.contains(loc) && loc != '/complete-profile') {
                pendingDeepLink = state.uri.toString();
              }
              return loc == '/splash' ? null : '/splash';
            }

            final user = authState.value;
            if (user == null) {
              pendingDeepLink = null;
              if (loc == '/splash') return '/welcome';
              if (_publicAuthRoutes.contains(loc)) return null;
              return '/welcome';
            }

            if (user.needsProfileCompletion) {
              return loc == '/complete-profile' ? null : '/complete-profile';
            }

            final ageCategory = resolveAgeCategory(user);
            if (ageCategory == AgeCategory.ineligible) {
              if (loc == '/age-eligibility' || loc == '/edit-profile') {
                return null;
              }
              return '/age-eligibility';
            }
            if (loc == '/age-eligibility') {
              return '/home';
            }

            if (_publicAuthRoutes.contains(loc) || loc == '/complete-profile') {
              final target = pendingDeepLink;
              pendingDeepLink = null;
              if (target != null && target.isNotEmpty) return target;
              return '/home';
            }
            return null;
          },
    routes: [
    GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/welcome',
      builder: (context, state) => const WelcomeScreen(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: '/complete-profile',
      builder: (context, state) => const CompleteProfileScreen(),
    ),
    GoRoute(
      path: '/age-eligibility',
      builder: (context, state) => const AgeEligibilityScreen(),
    ),
    if (kDebugMode && kIsWeb)
      GoRoute(
        path: '/garden-preview',
        builder: (context, state) => const DebugGardenWebPreview(),
      ),
    // Modal & Direct Action routes
    GoRoute(
      path: '/mood-checkin',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) {
        final preselect = state.uri.queryParameters['preselect'];
        return _AgeAwareRoute(
          childBuilder: (_) =>
              ChildMoodCheckinScreen(preselectedMood: preselect),
          seniorBuilder: (_) =>
              SeniorMoodCheckinScreen(preselectedMood: preselect),
          standardBuilder: (_) =>
              MoodCheckinScreen(preselectedMood: preselect),
        );
      },
    ),
    GoRoute(
      path: '/mood-history',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => _AgeAwareRoute(
        childBuilder: (_) => const ChildMoodHistoryScreen(),
        seniorBuilder: (_) => const SeniorMoodHistoryScreen(),
        standardBuilder: (_) => const MoodHistoryScreen(),
      ),
    ),
    GoRoute(
      path: '/wearable-scan',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => _AgeAwareRoute(
        childBuilder: (_) => const ChildSensorsScreen(),
        seniorBuilder: (_) => const SeniorSensorsScreen(),
        standardBuilder: (_) => const WearableScanScreen(),
      ),
    ),
    GoRoute(
      path: '/digital-twin-details',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => _AgeAwareRoute(
        childBuilder: (_) => const ChildDigitalTwinScreen(),
        seniorBuilder: (_) => const SeniorDigitalTwinScreen(),
        standardBuilder: (_) => const DigitalTwinScreen(),
      ),
    ),
    GoRoute(
      path: '/edit-profile',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => _AgeAwareRoute(
        childBuilder: (_) => const ChildEditProfileScreen(),
        seniorBuilder: (_) => const SeniorEditProfileScreen(),
        standardBuilder: (_) => const EditProfileScreen(),
      ),
    ),
    GoRoute(
      path: '/video-checkin',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => _AgeAwareRoute(
        childBuilder: (_) => const ChildVideoCheckinScreen(),
        seniorBuilder: (_) => const SeniorVideoCheckinScreen(),
        standardBuilder: (_) => const VideoCheckinScreen(),
      ),
    ),
    GoRoute(
      path: '/video-history',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => _AgeAwareRoute(
        childBuilder: (_) => const ChildVideoHistoryScreen(),
        seniorBuilder: (_) => const SeniorVideoHistoryScreen(),
        standardBuilder: (_) => const VideoCheckinHistoryScreen(),
      ),
    ),
    GoRoute(
      path: '/video-detail/:id',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return VideoCheckinDetailScreen(checkinId: id);
      },
    ),
    GoRoute(
      path: '/journals',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const JournalsListScreen(),
    ),
    GoRoute(
      path: '/reframes',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const ReframesListScreen(),
    ),
    // Child Dashboard routes
    GoRoute(
      path: '/child/my-parents',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const ChildMyParentsScreen(),
    ),
    GoRoute(
      path: '/child/achievements',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const ChildAchievementsScreen(),
    ),
    GoRoute(
      path: '/child/notifications',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const ChildNotificationsScreen(),
    ),
    GoRoute(
      path: '/child/language',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const ChildLanguageScreen(),
    ),
    GoRoute(
      path: '/child/sensors',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const ChildSensorsScreen(),
    ),
    GoRoute(
      path: '/child/mood-history',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const ChildMoodHistoryScreen(),
    ),
    GoRoute(
      path: '/child/meditation',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const ChildMeditationScreen(),
    ),
    // Senior Dashboard routes
    GoRoute(
      path: '/senior/meditation',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const SeniorMeditationScreen(),
    ),
    GoRoute(
      path: '/senior/family',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const SeniorFamilySupportScreen(),
    ),
    GoRoute(
      path: '/senior/notifications',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const SeniorNotificationsScreen(),
    ),
    GoRoute(
      path: '/senior/reports',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const SeniorReportsScreen(),
    ),
    GoRoute(
      path: '/senior/language',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const SeniorLanguageScreen(),
    ),
    // Stateful Shell Route for 7 Website Navigation Tabs
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return MainShellScreen(navigationShell: navigationShell);
      },
      branches: [
        // Tab 0: Home
        StatefulShellBranch(
          navigatorKey: shellNavigatorHome,
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomeDashboardScreen(),
            ),
          ],
        ),
        // Tab 1: Mindy AI
        StatefulShellBranch(
          navigatorKey: shellNavigatorMindy,
          routes: [
            GoRoute(
              path: '/mindy-chat',
              builder: (context, state) => _AgeAwareRoute(
                childBuilder: (_) => const ChildMindyChatScreen(),
                seniorBuilder: (_) => const SeniorMindyVoiceScreen(),
                standardBuilder: (_) => const MindyChatScreen(),
              ),
            ),
          ],
        ),
        // Tab 2: Digital Garden
        StatefulShellBranch(
          navigatorKey: shellNavigatorGarden,
          routes: [
            GoRoute(
              path: '/garden',
              builder: (context, state) => _AgeAwareRoute(
                childBuilder: (_) => const ChildDigitalGardenScreen(),
                seniorBuilder: (_) => const SeniorGardenScreen(),
                standardBuilder: (_) => const DigitalGardenScreen(),
              ),
            ),
          ],
        ),
        // Tab 3: Activities
        StatefulShellBranch(
          navigatorKey: shellNavigatorActivities,
          routes: [
            GoRoute(
              path: '/activities',
              builder: (context, state) => _AgeAwareRoute(
                childBuilder: (_) => const ChildActivitiesScreen(),
                seniorBuilder: (_) => const SeniorActivitiesScreen(),
                standardBuilder: (_) => const ActivitiesHubScreen(),
              ),
            ),
          ],
        ),
        // Tab 4: Health / Sensors
        StatefulShellBranch(
          navigatorKey: shellNavigatorWearable,
          routes: [
            GoRoute(
              path: '/wearable',
              builder: (context, state) => _AgeAwareRoute(
                childBuilder: (_) => const ChildSensorsScreen(),
                seniorBuilder: (_) => const SeniorSensorsScreen(),
                standardBuilder: (_) => const WearableScanScreen(),
              ),
            ),
          ],
        ),
        // Tab 5: Progress / Insights
        StatefulShellBranch(
          navigatorKey: shellNavigatorInsights,
          routes: [
            GoRoute(
              path: '/insights',
              builder: (context, state) => _AgeAwareRoute(
                childBuilder: (_) => const ChildInsightsScreen(),
                seniorBuilder: (_) => const SeniorInsightsScreen(),
                standardBuilder: (_) => const InsightsScreen(),
              ),
            ),
          ],
        ),
        // Tab 6: Profile
        StatefulShellBranch(
          navigatorKey: shellNavigatorProfile,
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
  );
}

final appRouter = createAppRouter();
