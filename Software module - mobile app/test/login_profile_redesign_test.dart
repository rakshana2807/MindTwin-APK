import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mindtwin_ai/app/theme.dart';
import 'package:mindtwin_ai/core/constants/app_strings.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/authentication/presentation/screens/login_screen.dart';
import 'package:mindtwin_ai/features/digital_twin/presentation/widgets/twin_3d_viewer_widget.dart';
import 'package:mindtwin_ai/features/digital_twin/presentation/widgets/twin_avatar_portrait.dart';
import 'package:mindtwin_ai/features/profile/presentation/screens/profile_screen.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestLoginProfileAuthController extends AuthController {
  bool failNextLogin = false;
  bool didLogout = false;
  String? loggedEmail;

  _TestLoginProfileAuthController(Ref ref, UserModel? initial)
      : super(
          ref,
          ref.read(authRepositoryProvider),
          ref.read(demoModeProvider.notifier),
        ) {
    disableAuthListenerForTest();
    state = AsyncValue.data(initial);
  }

  @override
  Future<void> checkCurrentUser() async {}

  @override
  Future<void> login(String email, String password) async {
    if (failNextLogin) {
      throw Exception('Invalid email or password.');
    }
    loggedEmail = email;
    final user = UserModel(
      id: 'uid_login_ok',
      email: email,
      fullName: 'Meera Nair',
      dateOfBirth: DateTime(1997, 4, 14),
      gender: UserGender.female,
      preferredLanguage: 'English',
      createdAt: DateTime(2026, 1, 1),
    );
    state = AsyncValue.data(user);
  }

  @override
  Future<void> logout() async {
    didLogout = true;
    state = const AsyncValue.data(null);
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
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    secureStore.clear();
  });

  group('MindTwin AI Login & Profile Redesign Verification', () {
    testWidgets('LoginScreen preserves MindTwin branding, password toggle, validation, error state, Forgot Password, Register, and Login', (WidgetTester tester) async {
      late _TestLoginProfileAuthController authCtrl;

      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/welcome',
            builder: (_, __) => const Scaffold(body: Text('Welcome Destination')),
          ),
          GoRoute(
            path: '/login',
            builder: (_, __) => const LoginScreen(),
          ),
          GoRoute(
            path: '/register',
            builder: (_, __) => const Scaffold(body: Text('Register Destination')),
          ),
          GoRoute(
            path: '/forgot-password',
            builder: (_, __) => const Scaffold(body: Text('Forgot Password Destination')),
          ),
          GoRoute(
            path: '/home',
            builder: (_, __) => const Scaffold(body: Text('Home Destination')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) {
              authCtrl = _TestLoginProfileAuthController(ref, null)
                ..failNextLogin = true;
              return authCtrl;
            }),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // MindTwin AI identity preserved cleanly
      expect(find.text(AppStrings.appName), findsOneWidget);
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.byKey(const Key('login_email_field')), findsOneWidget);
      expect(find.byKey(const Key('login_password_field')), findsOneWidget);
      expect(find.byKey(const Key('login_forgot_password_btn')), findsOneWidget);
      expect(find.byKey(const Key('login_register_btn')), findsOneWidget);
      expect(find.byKey(const Key('login_submit_btn')), findsOneWidget);

      // No unsupported social login buttons or fake Remember Me checkbox added
      expect(find.textContaining('Google'), findsNothing);
      expect(find.textContaining('Facebook'), findsNothing);
      expect(find.textContaining('Discord'), findsNothing);
      expect(find.text('Remember Me'), findsNothing);

      // Show/hide password toggle works
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
      await tester.tap(find.byKey(const Key('login_toggle_password_btn')));
      await tester.pump();
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

      // Authentication error state renders cleanly on invalid credentials
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'meera@mindtwin.ai',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'secret123',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_btn')));
      await tester.tap(find.byKey(const Key('login_submit_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_error_banner')), findsOneWidget);

      // Forgot Password navigation works
      await tester.tap(find.byKey(const Key('login_forgot_password_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Forgot Password Destination'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();

      // Register navigation works
      await tester.ensureVisible(find.byKey(const Key('login_register_btn')));
      await tester.tap(find.byKey(const Key('login_register_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Register Destination'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();

      // Successful login navigates to /home
      authCtrl.failNextLogin = false;
      await tester.ensureVisible(find.byKey(const Key('login_submit_btn')));
      await tester.tap(find.byKey(const Key('login_submit_btn')));
      await tester.pumpAndSettle();
      expect(authCtrl.loggedEmail, 'meera@mindtwin.ai');
      expect(find.text('Home Destination'), findsOneWidget);
    });

    testWidgets('ProfileScreen displays user info, 3D Digital Twin, light/dark toggle, settings & logout confirmation', (WidgetTester tester) async {
      late _TestLoginProfileAuthController authCtrl;
      final femaleUser = UserModel(
        id: 'uid_profile_redesign',
        email: 'kavya@mindtwin.ai',
        fullName: 'Kavya Rao',
        dateOfBirth: DateTime(1998, 9, 5),
        gender: UserGender.female,
        preferredLanguage: 'Hindi',
        createdAt: DateTime(2026, 1, 1),
      );

      final router = GoRouter(
        initialLocation: '/profile',
        routes: [
          GoRoute(
            path: '/welcome',
            builder: (_, __) => const Scaffold(body: Text('Welcome Destination')),
          ),
          GoRoute(
            path: '/profile',
            builder: (_, __) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/edit-profile',
            builder: (_, __) => const Scaffold(body: Text('Edit Profile Screen')),
          ),
          GoRoute(
            path: '/digital-twin-details',
            builder: (_, __) => const Scaffold(body: Text('Digital Twin Details Screen')),
          ),
          GoRoute(
            path: '/wearable-scan',
            builder: (_, __) => const Scaffold(body: Text('Wearable Scan Screen')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) {
              authCtrl = _TestLoginProfileAuthController(ref, femaleUser);
              return authCtrl;
            }),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              final themeMode = ref.watch(themeModeProvider);
              return MaterialApp.router(
                routerConfig: router,
                theme: ThemeData.light(),
                darkTheme: ThemeData.dark(),
                themeMode: themeMode,
              );
            },
          ),
        ),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Profile header & identity + gender-locked 3D Twin preserved
      expect(find.text('Kavya Rao'), findsOneWidget);
      expect(find.text('kavya@mindtwin.ai'), findsOneWidget);
      expect(find.text('Female Digital Twin'), findsOneWidget);
      expect(find.byType(TwinAvatarPortrait), findsOneWidget);
      expect(find.byType(Twin3DViewerWidget), findsOneWidget);
      expect(find.byKey(const ValueKey('twin_3d_vm_placeholder_female')), findsOneWidget);

      // Theme toggle updates themeMode cleanly between light and dark
      final switchFinder = find.byKey(const Key('profile_dark_theme_switch'));
      await tester.ensureVisible(switchFinder);
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProfileScreen)),
      );
      expect(container.read(themeModeProvider), ThemeMode.dark);

      // Toggle back to light cleanly
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.light);

      // Privacy & Security + Sign Out confirmation dialog
      expect(find.text('Privacy & Account Security'), findsOneWidget);
      final logoutBtn = find.byKey(const Key('profile_logout_btn'));
      await tester.ensureVisible(logoutBtn);
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();

      // Confirmation dialog asks before logging out; Cancel keeps user signed in
      expect(find.text('Sign Out?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(authCtrl.didLogout, isFalse);

      // Confirming Sign Out logs out and redirects to /welcome
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_logout_btn')));
      await tester.pumpAndSettle();
      expect(authCtrl.didLogout, isTrue);
      expect(find.text('Welcome Destination'), findsOneWidget);
    });

    testWidgets(
      'ProfileScreen renders without clipping or RenderFlex overflow on narrow 320px screen with long text and Light/Dark themes',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final longProfileUser = UserModel(
          id: 'uid_profile_narrow',
          email: 'alexander.ramakrishnan.longname@mindtwin.wellness.example.com',
          fullName: 'Alexander Ramakrishnan Narayanan',
          dateOfBirth: DateTime(1994, 5, 19),
          gender: UserGender.male,
          preferredLanguage: 'Tamil',
          createdAt: DateTime(2026, 1, 1),
        );

        final router = GoRouter(
          initialLocation: '/profile',
          routes: [
            GoRoute(
              path: '/profile',
              builder: (_, __) => const ProfileScreen(),
            ),
            GoRoute(
              path: '/edit-profile',
              builder: (_, __) => const Scaffold(body: Text('Edit')),
            ),
            GoRoute(
              path: '/digital-twin-details',
              builder: (_, __) => const Scaffold(body: Text('Twin')),
            ),
            GoRoute(
              path: '/wearable-scan',
              builder: (_, __) => const Scaffold(body: Text('Wearable')),
            ),
            GoRoute(
              path: '/welcome',
              builder: (_, __) => const Scaffold(body: Text('Welcome')),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateProvider.overrideWith(
                (ref) => _TestLoginProfileAuthController(ref, longProfileUser),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                final themeMode = ref.watch(themeModeProvider);
                return MaterialApp.router(
                  routerConfig: router,
                  theme: AppTheme.lightTheme,
                  darkTheme: AppTheme.darkTheme,
                  themeMode: themeMode,
                );
              },
            ),
          ),
        );
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(tester.takeException(), isNull);
        expect(find.text('Alexander Ramakrishnan Narayanan'), findsOneWidget);
        expect(
          find.text('alexander.ramakrishnan.longname@mindtwin.wellness.example.com'),
          findsOneWidget,
        );
        expect(find.text('Male Digital Twin'), findsOneWidget);
        expect(find.byType(Twin3DViewerWidget), findsOneWidget);

        // Switch into Midnight Frost dark theme and verify zero overflows
        final switchFinder = find.byKey(const Key('profile_dark_theme_switch'));
        await tester.ensureVisible(switchFinder);
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Scroll all the way down to Delete Account to confirm full scroll & spacing
        final deleteFinder =
            find.byKey(const Key('profile_delete_account_btn'));
        await tester.ensureVisible(deleteFinder);
        await tester.pumpAndSettle();
        expect(find.text('Delete Account & Reset Data'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
