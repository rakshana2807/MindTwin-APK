import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mindtwin_ai/app/theme.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/home/presentation/screens/main_shell_screen.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/services/firebase/firebase_config.dart';
import 'package:mindtwin_ai/services/firebase/firestore_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  const expectedDestinations = [
    ('Home', '/home'),
    ('Mindy', '/mindy-chat'),
    ('Garden', '/garden'),
    ('Practices', '/activities'),
    ('Vitals', '/wearable'),
    ('Insights', '/insights'),
    ('Profile', '/profile'),
  ];

  setUpAll(() {
    const ch = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ch, (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => ['wifi'],
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (_) async => null,
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.simulateCloudOffline = false;
    FirebaseConfig.configureForTesting(
      auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'uid_nav_test', email: 'nav@mindtwin.ai'),
      ),
      firestore: FakeFirebaseFirestore(),
    );
  });

  tearDown(() {
    FirebaseConfig.resetForTesting();
  });

  final testUser = UserModel(
    id: 'uid_nav_test',
    email: 'nav@mindtwin.ai',
    fullName: 'Nadia Tester',
    dateOfBirth: DateTime(1998, 4, 20),
    gender: UserGender.female,
    createdAt: DateTime(2026, 1, 1),
  );

  GoRouter buildShellTestRouter() {
    return GoRouter(
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return MainShellScreen(navigationShell: navigationShell);
          },
          branches: [
            for (final (label, path) in expectedDestinations)
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: path,
                    builder: (context, state) => Center(child: Text('Tab: $label')),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  Future<GoRouter> pumpShell(
    WidgetTester tester, {
    required Size size,
    FakeViewPadding viewPadding = FakeViewPadding.zero,
    double textScale = 1.0,
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = viewPadding;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetPadding();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    final router = buildShellTestRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _TestAuthNotifier(ref, testUser),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  void verifyCompactCenteredNavLayout(
    WidgetTester tester, {
    required bool checkFullWidthTextFit,
  }) {
    final navFinder = find.byType(NavigationBar);
    final navRowFinder = find
        .descendant(
          of: navFinder,
          matching: find.byType(Row),
        )
        .first;
    final rowRect = tester.getRect(navRowFinder);
    expect(rowRect.height, closeTo(58.0, 0.1));

    final labelCenterYs = <double>[];
    final iconCenterYs = <double>[];

    for (final (label, _) in expectedDestinations) {
      final textFinder = find.descendant(
        of: navFinder,
        matching: find.text(label),
      );
      expect(textFinder, findsOneWidget);

      final textRect = tester.getRect(textFinder);
      final renderObj = tester.renderObject(textFinder);
      expect(renderObj, isA<RenderParagraph>());
      final paragraph = renderObj as RenderParagraph;
      expect(
        paragraph.maxLines,
        1,
        reason: 'Label "$label" must enforce maxLines: 1 at width ${rowRect.width}',
      );
      expect(
        paragraph.softWrap,
        isFalse,
        reason: 'Label "$label" must disable softWrap at width ${rowRect.width}',
      );
      if (checkFullWidthTextFit) {
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: 'Label "$label" truncated unexpectedly at width ${rowRect.width}',
        );
      }
      expect(
        textRect.height,
        lessThanOrEqualTo(16.0),
        reason: 'Label "$label" height exceeded single-line bounds: ${textRect.height}',
      );
      expect(textRect.top, greaterThanOrEqualTo(rowRect.top));
      expect(textRect.bottom, lessThanOrEqualTo(rowRect.bottom));

      labelCenterYs.add(textRect.center.dy);
    }

    final iconsFinder = find.descendant(
      of: navFinder,
      matching: find.byType(Icon),
    );
    expect(iconsFinder, findsNWidgets(expectedDestinations.length));
    for (var i = 0; i < expectedDestinations.length; i++) {
      final iconRect = tester.getRect(iconsFinder.at(i));
      iconCenterYs.add(iconRect.center.dy);
    }

    // All 7 labels and icons align consistently on one horizontal band.
    for (var i = 1; i < expectedDestinations.length; i++) {
      expect(
        (labelCenterYs[i] - labelCenterYs[0]).abs(),
        lessThanOrEqualTo(1.5),
      );
      expect(
        (iconCenterYs[i] - iconCenterYs[0]).abs(),
        lessThanOrEqualTo(1.5),
      );
    }

    // Combined icon + label span is balanced inside the 58dp destination slot.
    final firstTextRect = tester.getRect(
      find.descendant(
        of: navFinder,
        matching: find.text(expectedDestinations.first.$1),
      ),
    );
    final firstIconRect = tester.getRect(iconsFinder.first);
    expect(firstTextRect.top, greaterThanOrEqualTo(firstIconRect.bottom - 1.0));
    expect(firstIconRect.top - rowRect.top, greaterThanOrEqualTo(3.0));
    expect(rowRect.bottom - firstTextRect.bottom, greaterThanOrEqualTo(3.0));

    final contentMidY = (firstIconRect.top + firstTextRect.bottom) / 2;
    expect((contentMidY - rowRect.center.dy).abs(), lessThanOrEqualTo(4.0));
  }

  group('Bottom Navigation Bar Layout & SafeArea Verification', () {
    testWidgets(
      'Renders compact 58dp bar without extra padding when system insets are zero',
      (tester) async {
        await pumpShell(tester, size: const Size(360, 780));

        expect(tester.takeException(), isNull);
        final navRect = tester.getRect(find.byType(NavigationBar));
        expect(navRect.height, closeTo(58.0, 0.1));
        expect(navRect.bottom, closeTo(780.0, 0.1));

        verifyCompactCenteredNavLayout(tester, checkFullWidthTextFit: false);
      },
    );

    testWidgets(
      'Respects Android gesture (24dp) and 3-button (48dp) bottom insets once without SafeArea doubling',
      (tester) async {
        // Android gesture navigation bar inset
        await pumpShell(
          tester,
          size: const Size(390, 844),
          viewPadding: const FakeViewPadding(top: 44, bottom: 24),
        );
        expect(tester.takeException(), isNull);
        var navRect = tester.getRect(find.byType(NavigationBar));
        expect(navRect.height, closeTo(58.0 + 24.0, 0.1));
        expect(navRect.bottom, closeTo(844.0, 0.1));
        verifyCompactCenteredNavLayout(tester, checkFullWidthTextFit: false);

        // Android 3-button navigation bar inset
        await pumpShell(
          tester,
          size: const Size(360, 800),
          viewPadding: const FakeViewPadding(top: 44, bottom: 48),
        );
        expect(tester.takeException(), isNull);
        navRect = tester.getRect(find.byType(NavigationBar));
        expect(navRect.height, closeTo(58.0 + 48.0, 0.1));
        expect(navRect.bottom, closeTo(800.0, 0.1));
        verifyCompactCenteredNavLayout(tester, checkFullWidthTextFit: false);
      },
    );

    testWidgets(
      'Maintains compact single-line layout across compact (320px) to tablet (800px) widths, Dark theme, and 1.25x text scale',
      (tester) async {
        for (final width in [320.0, 360.0, 412.0, 800.0]) {
          await pumpShell(
            tester,
            size: Size(width, 780),
            viewPadding: const FakeViewPadding(top: 32, bottom: 24),
            textScale: 1.25,
            themeMode: width == 360.0 ? ThemeMode.dark : ThemeMode.light,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'Unexpected layout exception at width $width',
          );
          final navRect = tester.getRect(find.byType(NavigationBar));
          expect(navRect.height, closeTo(58.0 + 24.0, 0.1));
          verifyCompactCenteredNavLayout(
            tester,
            checkFullWidthTextFit: width >= 800.0,
          );
        }
      },
    );

    testWidgets(
      'Preserves all 7 destinations, routes, and selected states when switching tabs',
      (tester) async {
        final router = await pumpShell(
          tester,
          size: const Size(390, 844),
          viewPadding: const FakeViewPadding(top: 44, bottom: 24),
        );

        final initialNav = tester.widget<NavigationBar>(find.byType(NavigationBar));
        expect(initialNav.destinations.length, 7);
        expect(initialNav.selectedIndex, 0);
        expect(find.text('Tab: Home'), findsOneWidget);

        for (var i = 1; i < expectedDestinations.length; i++) {
          final (label, routePath) = expectedDestinations[i];
          await tester.tap(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text(label),
            ),
          );
          await tester.pumpAndSettle();

          final updatedNav = tester.widget<NavigationBar>(find.byType(NavigationBar));
          expect(updatedNav.selectedIndex, i);
          expect(router.routeInformationProvider.value.uri.path, routePath);
          expect(find.text('Tab: $label'), findsOneWidget);
        }

        // Switch back to Home destination
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Home'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
          0,
        );
        expect(router.routeInformationProvider.value.uri.path, '/home');
      },
    );
  });
}
