import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/features/activities/domain/activity_models.dart';
import 'package:mindtwin_ai/features/activities/domain/journal_entry_model.dart';
import 'package:mindtwin_ai/features/activities/presentation/screens/journals_list_screen.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/activity_modal_sheet.dart';
import 'package:mindtwin_ai/features/activities/presentation/widgets/interactive/cloud_drawing_widget.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/wearable/domain/ble_device_model.dart';
import 'package:mindtwin_ai/features/wearable/domain/sensor_data_model.dart';
import 'package:mindtwin_ai/features/wearable/presentation/screens/wearable_scan_screen.dart';
import 'package:mindtwin_ai/features/wearable/presentation/widgets/sensor_gauge_card.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/repositories/reflection_repository.dart';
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

class _TestWearableController extends WearableController {
  _TestWearableController(
    super.repo,
    super.uid, {
    required WearableState initialState,
  }) : super(isDemoMode: false) {
    state = initialState;
  }

  @override
  Future<void> startScan() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
        mockUser: MockUser(uid: 'uid_ux_user', email: 'ux@mindtwin.ai'),
      ),
      firestore: FakeFirebaseFirestore(),
    );
  });

  tearDown(() {
    FirebaseConfig.resetForTesting();
  });

  final testUser = UserModel(
    id: 'uid_ux_user',
    email: 'ux@mindtwin.ai',
    fullName: 'Asha Tester',
    dateOfBirth: DateTime(1998, 4, 20),
    gender: UserGender.female,
    createdAt: DateTime(2026, 1, 1),
  );

  group('1. ESP32 Wearable Device Screen Responsiveness', () {
    testWidgets(
      'Renders 2-column aligned sensor cards with Thermal Sensor on 320px phone at 1.25x text scale without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final reading = SensorData(
          heartRate: 74,
          spo2: 98.4,
          eda: 3.42,
          skinTemperature: 34.8,
          timestamp: DateTime.now().subtract(const Duration(minutes: 2)),
          isSimulated: false,
        );
        const device = BleDeviceInfo(
          id: 'ESP32_MINDTWIN_01',
          name: 'MindTwin ESP32 Band Pro Ultra',
          rssi: -58,
          isConnected: true,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateProvider
                  .overrideWith((ref) => _TestAuthNotifier(ref, testUser)),
              wearableProvider.overrideWith(
                (ref) => _TestWearableController(
                  ref.read(wearableRepositoryProvider),
                  testUser.id,
                  initialState: WearableState(
                    isConnected: true,
                    connectedDevice: device,
                    discoveredDevices: const [device],
                    latestReading: reading,
                  ),
                ),
              ),
            ],
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.25),
                ),
                child: child!,
              ),
              home: const WearableScanScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Hardware Status'), findsOneWidget);
        expect(find.text('PPG Rhythm Stream'), findsOneWidget);
        expect(find.text('Thermal Sensor'), findsOneWidget);
        expect(find.text('GSR Sensor'), findsOneWidget);
        expect(find.text('MAX30102'), findsNWidgets(2));
        expect(find.text('Heart Rate'), findsOneWidget);
        expect(find.text('Blood Oxygen'), findsOneWidget);
        expect(find.text('Electrodermal (EDA)'), findsOneWidget);
        expect(find.text('Skin Temperature'), findsOneWidget);

        // Verify all 4 SensorGaugeCards stay in-bounds and form aligned 2-column rows
        final cards = find.byType(SensorGaugeCard);
        expect(cards, findsNWidgets(4));

        final r0 = tester.getRect(cards.at(0));
        final r1 = tester.getRect(cards.at(1));
        final r2 = tester.getRect(cards.at(2));
        final r3 = tester.getRect(cards.at(3));

        expect(r0.top, equals(r1.top));
        expect(r0.height, equals(r1.height));
        expect(r1.right, lessThanOrEqualTo(320));

        expect(r2.top, equals(r3.top));
        expect(r2.height, equals(r3.height));
        expect(r3.right, lessThanOrEqualTo(320));
      },
    );
  });

  group('2. Journals Details Bottom Sheet Layout & Interactions', () {
    testWidgets(
      'Handles long titles & bodies cleanly on 320x560 mobile with single-line Delete and balanced Edit Journal buttons',
      (tester) async {
        tester.view.physicalSize = const Size(320, 560);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final longEntry = JournalEntry(
          id: 'jrn_ux_long',
          userId: testUser.id,
          title:
              'Morning Reflection on Navigating Busy Sprint Milestones With Calm Steady Breath',
          content: List.filled(
            10,
            'Taking a quiet pause helped separate urgent tasks from noise and restored steady focus across the afternoon.',
          ).join('\n\n'),
          promptUsed: 'What helped you feel grounded right before lunch?',
          moodTag: 'Grounded',
          createdAt: DateTime(2026, 12, 7, 9, 30),
          updatedAt: DateTime(2026, 12, 7, 10, 15),
        );
        await ReflectionRepository().saveJournal(testUser.id, longEntry);

        final container = ProviderContainer(
          overrides: [
            authStateProvider
                .overrideWith((ref) => _TestAuthNotifier(ref, testUser)),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: JournalsListScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('journal_card_jrn_ux_long')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final deleteBtnFinder =
            find.byKey(const Key('journal_reader_delete_jrn_ux_long'));
        final editBtnFinder =
            find.byKey(const Key('journal_reader_edit_jrn_ux_long'));
        final closeBtnFinder =
            find.byKey(const Key('journal_reader_close_jrn_ux_long'));

        expect(deleteBtnFinder, findsOneWidget);
        expect(editBtnFinder, findsOneWidget);
        expect(closeBtnFinder, findsOneWidget);

        // Close button stays aligned and completely within screen bounds
        final closeRect = tester.getRect(closeBtnFinder);
        expect(closeRect.right, lessThanOrEqualTo(320));
        expect(closeRect.top, greaterThanOrEqualTo(0));

        // Delete & Edit Journal buttons have balanced proportions & equal 48px+ heights
        final deleteRect = tester.getRect(deleteBtnFinder);
        final editRect = tester.getRect(editBtnFinder);
        expect(deleteRect.height, greaterThanOrEqualTo(48));
        expect(editRect.height, greaterThanOrEqualTo(48));
        expect((deleteRect.height - editRect.height).abs(), lessThanOrEqualTo(1));
        expect(deleteRect.width, greaterThanOrEqualTo(100));
        expect(editRect.width, greaterThanOrEqualTo(120));

        // Delete button label MUST stay on one single line cleanly
        final deleteLabelFinder = find.descendant(
          of: deleteBtnFinder,
          matching: find.text('Delete'),
        );
        expect(deleteLabelFinder, findsOneWidget);
        expect(tester.getSize(deleteLabelFinder).height, lessThan(26.0));

        // Edit flow works smoothly from reader sheet
        await tester.tap(editBtnFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('journal_title_input')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('journal_title_input')),
          'Edited Calm Milestone',
        );
        await tester.ensureVisible(find.byKey(const Key('journal_save_btn')));
        await tester.tap(find.byKey(const Key('journal_save_btn')));
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 120)));
        await tester.pumpAndSettle();
        expect(find.text('Edited Calm Milestone'), findsOneWidget);

        // Reopen reader & verify Delete flow removes entry cleanly
        await tester.tap(find.byKey(const Key('journal_card_jrn_ux_long')));
        await tester.pumpAndSettle();
        await tester.tap(deleteBtnFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm_delete_journal_btn')));
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 120)));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('journals_empty_state')), findsOneWidget);
      },
    );
  });

  group('3. Cloud Drawing Smooth Mobile Drag, Selection & Sheet Integration', () {
    testWidgets(
      'Allows off-center grab of small items, smooth vertical/horizontal drag inside scrollable ModalBottomSheet, canvas clamping, overlap selection & explicit deselect',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final cloudActivity =
            activityCatalog.firstWhere((a) => a.id == 'cloud-drawing');
        final container = ProviderContainer(
          overrides: [
            authStateProvider
                .overrideWith((ref) => _TestAuthNotifier(ref, testUser)),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: ctx,
                          isScrollControlled: true,
                          builder: (_) => ActivityModalSheet(
                            activity: cloudActivity,
                            onComplete: (_) {},
                            onClose: () => Navigator.pop(ctx),
                          ),
                        );
                      },
                      child: const Text('Open Cloud Drawing'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Cloud Drawing'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Play Gentle Mode'));
        await tester.pumpAndSettle();
        expect(find.byType(CloudDrawingWidget), findsOneWidget);

        // Add Cloud shape first, then Emoji on top and shrink Emoji smaller
        await tester.tap(find.byKey(const Key('cd_tab_shapes')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('cd_shape_cloud')));
        await tester.pump();

        await tester.tap(find.byKey(const Key('cd_tab_emojis')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('cd_emoji_✨')));
        await tester.pump();

        await tester.tap(find.byKey(const Key('cd_resize_down')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('cd_resize_down')));
        await tester.pump();
        expect(find.text('Selected: ✨'), findsOneWidget);

        final placedFinder = find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('cd_placed_'),
        );
        expect(placedFinder, findsNWidgets(2));

        final cloudKey = tester.widget<SizedBox>(placedFinder.at(0)).key!;
        final sparkleKey = tester.widget<SizedBox>(placedFinder.at(1)).key!;
        final sparkleFinder = find.byKey(sparkleKey);
        final cloudFinder = find.byKey(cloudKey);
        final initialCenter = tester.getCenter(sparkleFinder);
        final cloudInitialCenter = tester.getCenter(cloudFinder);

        // Grab 20px off-center (inside generous >=64dp touch target) & drag straight down inside scrollable ModalBottomSheet
        final offCenterGrab = initialCenter + const Offset(20, -18);
        await tester.timedDragFrom(
          offCenterGrab,
          const Offset(0, 52),
          const Duration(milliseconds: 200),
        );
        await tester.pumpAndSettle();

        // Sheet did NOT close or scroll away, emoji moved down smoothly, AND remains selected!
        expect(find.byType(CloudDrawingWidget), findsOneWidget);
        expect(find.text('Selected: ✨'), findsOneWidget);
        final afterVerticalCenter = tester.getCenter(sparkleFinder);
        expect(afterVerticalCenter.dy - initialCenter.dy, greaterThan(35));

        // Drag diagonally far past right/bottom canvas boundary -> stays cleanly inside canvas!
        final canvasRect =
            tester.getRect(find.byKey(const Key('cd_canvas_gesture_area')));
        await tester.timedDragFrom(
          afterVerticalCenter,
          const Offset(400, 400),
          const Duration(milliseconds: 220),
        );
        await tester.pumpAndSettle();

        final clampedRect = tester.getRect(sparkleFinder);
        expect(clampedRect.right, lessThanOrEqualTo(canvasRect.right));
        expect(clampedRect.bottom, lessThanOrEqualTo(canvasRect.bottom));
        expect(clampedRect.left, greaterThanOrEqualTo(canvasRect.left));
        expect(clampedRect.top, greaterThanOrEqualTo(canvasRect.top));
        expect(find.text('Selected: ✨'), findsOneWidget);

        // Freehand brush stroke on empty canvas does NOT accidentally deselect ✨
        await tester.timedDragFrom(
          canvasRect.topLeft + const Offset(24, 24),
          const Offset(40, 20),
          const Duration(milliseconds: 120),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('1 strokes'), findsOneWidget);
        expect(find.text('Selected: ✨'), findsOneWidget);

        // Tapping the Cloud shape switches selection predictably
        await tester.tapAt(cloudInitialCenter);
        await tester.pump();
        expect(find.text('Selected: cloud'), findsOneWidget);

        // Explicit Deselect button clears selection cleanly
        await tester.tap(find.byKey(const Key('cd_deselect_btn')));
        await tester.pump();
        expect(find.textContaining('Selected:'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('4. Cloud Drawing Expanded Colour Palette & Custom Picker', () {
    testWidgets(
      'Provides categorized palettes (Basic, Pastel, Vibrant, Deep, Warm, Cool, Neutral), recolors selected shapes, opens Custom colour picker without covering canvas, and preserves Undo',
      (tester) async {
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer(
          overrides: [
            authStateProvider
                .overrideWith((ref) => _TestAuthNotifier(ref, testUser)),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: CloudDrawingWidget(onFinish: (_) {}),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('cd_expanded_palette')), findsOneWidget);

        // Palette does NOT overlap or cover the drawing canvas
        final canvasRect =
            tester.getRect(find.byKey(const Key('cd_canvas_gesture_area')));
        final paletteRect =
            tester.getRect(find.byKey(const Key('cd_expanded_palette')));
        expect(paletteRect.top, greaterThanOrEqualTo(canvasRect.bottom));

        // Verify all requested colour categories are accessible & populated
        for (final cat in [
          ('all', 'All'),
          ('basic', 'Basic'),
          ('pastel', 'Pastel'),
          ('vibrant', 'Vibrant'),
          ('deep', 'Deep'),
          ('warm', 'Warm'),
          ('cool', 'Cool'),
          ('neutral', 'Neutral'),
        ]) {
          final tab = find.byKey(Key('cd_palette_cat_${cat.$1}'));
          await tester.ensureVisible(tab);
          expect(find.descendant(of: tab, matching: find.text(cat.$2)),
              findsOneWidget);
          await tester.tap(tab);
          await tester.pump();
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key as ValueKey<String>).value.startsWith('cd_swatch_'),
            ),
            findsAtLeastNWidgets(4),
          );
        }

        // Switch to Basic, add a Cloud shape, then recolor it via Pastel swatch
        await tester.ensureVisible(find.byKey(const Key('cd_palette_cat_basic')));
        await tester.tap(find.byKey(const Key('cd_palette_cat_basic')));
        await tester.pump();
        await tester.ensureVisible(find.byKey(const Key('cd_tab_shapes')));
        await tester.tap(find.byKey(const Key('cd_tab_shapes')));
        await tester.pump();
        await tester.ensureVisible(find.byKey(const Key('cd_shape_cloud')));
        await tester.tap(find.byKey(const Key('cd_shape_cloud')));
        await tester.pump();
        expect(find.text('Selected: cloud'), findsOneWidget);

        final placedCloud = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('cd_placed_'),
        );
        expect(placedCloud, findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('cd_palette_cat_pastel')));
        await tester.tap(find.byKey(const Key('cd_palette_cat_pastel')));
        await tester.pump();
        const pastelLavender = Color(0xFFDDD6FE);
        final lavenderSwatch =
            find.byKey(Key('cd_swatch_${pastelLavender.toARGB32()}'));
        await tester.ensureVisible(lavenderSwatch);
        await tester.tap(lavenderSwatch);
        await tester.pump();

        expect(find.textContaining('Updated cloud colour'), findsOneWidget);

        // Verify Custom Colour Picker dialog opens cleanly & adds custom swatch
        await tester.ensureVisible(find.byKey(const Key('cd_custom_color_btn')));
        await tester.tap(find.byKey(const Key('cd_custom_color_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Custom Colour'), findsOneWidget);
        expect(find.text('Hue'), findsOneWidget);
        expect(find.text('Saturation'), findsOneWidget);
        expect(find.text('Lightness'), findsOneWidget);

        // Adjust hue slider cleanly inside Custom Colour dialog and apply custom colour
        final hueSlider = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Slider),
        ).first;
        await tester.drag(hueSlider, const Offset(80, 0));
        await tester.pump();
        await tester.tap(find.byKey(const Key('cd_apply_custom_color_btn')));
        await tester.pumpAndSettle();

        expect(find.textContaining('Updated cloud colour'), findsOneWidget);

        // Undo reverts shape color back cleanly
        await tester.ensureVisible(find.byKey(const Key('cd_undo_btn')));
        await tester.tap(find.byKey(const Key('cd_undo_btn')));
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
