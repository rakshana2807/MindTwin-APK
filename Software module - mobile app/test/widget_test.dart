import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/app/app.dart';
import 'package:mindtwin_ai/core/constants/app_strings.dart';
import 'package:mindtwin_ai/features/authentication/domain/user_model.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_entry_model.dart';
import 'package:mindtwin_ai/features/wearable/domain/sensor_data_model.dart';
import 'package:mindtwin_ai/services/ai/mindy_ai_rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Domain Models & Utilities Tests', () {
    test('SensorData parses valid BLE JSON payload safely', () {
      const payload =
          '{"hr": 76.5, "spo2": 98.2, "eda": 3.42, "act": "Resting", "temp": 34.6, "bat": 90}';
      final data = SensorData.fromBlePayload(payload);

      expect(data.heartRate, 76.5);
      expect(data.spo2, 98.2);
      expect(data.eda, 3.42);
      expect(data.activity, 'Resting');
      expect(data.skinTemperature, 34.6);
      expect(data.batteryPercent, 90);
      expect(data.isSimulated, false);
    });

    test('SensorData parses comma-separated BLE payload safely', () {
      const payload = '72, 98.0, 3.1, Walking, 34.1, 85';
      final data = SensorData.fromBlePayload(payload);

      expect(data.heartRate, 72.0);
      expect(data.spo2, 98.0);
      expect(data.eda, 3.1);
      expect(data.activity, 'Walking');
      expect(data.skinTemperature, 34.1);
      expect(data.batteryPercent, 85);
    });

    test('MoodEntry model serializes and deserializes correctly', () {
      final entry = MoodEntry(
        id: 'mood_test',
        userId: 'usr_1',
        mood: 'Calm',
        intensity: 8,
        notes: 'Midday reflection test',
        emotionTags: const ['Centered', 'Peaceful'],
        timestamp: DateTime(2026, 11, 14, 12, 0),
      );

      final map = entry.toMap();
      final reconstructed = MoodEntry.fromMap(map);

      expect(reconstructed.id, entry.id);
      expect(reconstructed.mood, 'Calm');
      expect(reconstructed.intensity, 8);
      expect(reconstructed.emotionTags, contains('Centered'));
    });

    test('UserModel demo user factory creates expected profile', () {
      final demo = UserModel.demoUser();
      expect(demo.email, 'alex.wellness@mindtwin.ai');
      expect(demo.isDemoMode, true);
      expect(demo.preferredLanguage, 'English');
    });

    test('Mindy AI accurately identifies crisis queries for safety response', () {
      expect(MindyAiRules.isCrisisQuery('I am feeling so overwhelmed I want to end my life'), true);
      expect(MindyAiRules.isCrisisQuery('How is my wellness report this week?'), false);
      expect(MindyAiRules.isCrisisQuery('Help me relax with a breathing exercise'), false);
      expect(MindyAiRules.isCrisisQuery('tharkolai panna thonudhu'), true);
    });
  });

  group('MindTwinApp Widget Smoke Test', () {
    testWidgets('App renders splash screen successfully', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const ProviderScope(
          child: MindTwinApp(),
        ),
      );

      // Verify the app name is displayed on splash screen
      expect(find.text(AppStrings.appName), findsOneWidget);
      expect(find.text(AppStrings.appTagline), findsOneWidget);

      // Allow initial auth restoration + reactive router redirect to settle
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    });
  });
}
