import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mindtwin_ai/core/constants/app_constants.dart';
import 'package:mindtwin_ai/core/errors/failures.dart';
import 'package:mindtwin_ai/features/mindy_chat/domain/chat_message_model.dart';
import 'package:mindtwin_ai/services/ai/gemini_ai_service.dart';
import 'package:mindtwin_ai/services/api/api_client.dart';
import 'package:mindtwin_ai/services/api/fastapi_digital_twin_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 1 Backend Connectivity & Endpoint Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('AppConstants match actual FastAPI backend routes', () {
      expect(AppConstants.endpointRoot, '/');
      expect(AppConstants.endpointHealth, '/health');
      expect(AppConstants.endpointChat, '/api/chat');
      expect(AppConstants.endpointCompanionChat, '/api/companion/chat');
    });

    test('ApiClient normalizes URLs, strips trailing slashes, and persists saved base URL', () async {
      expect(ApiClient.normalizeBaseUrl(' http://192.168.1.25:8000/// '), 'http://192.168.1.25:8000');
      expect(ApiClient.normalizeBaseUrl('192.168.1.25:8000/'), 'http://192.168.1.25:8000');
      expect(ApiClient.normalizeBaseUrl('https://api.mindtwin.ai/'), 'https://api.mindtwin.ai');
      expect(ApiClient.normalizeBaseUrl('ftp://invalid-host'), isNull);
      expect(ApiClient.normalizeBaseUrl('   '), isNull);

      final client = ApiClient(client: MockClient((_) async => http.Response('{}', 200)));

      // Verify platform-aware default before setting custom URL
      final initialDefault = await client.getBaseUrl();
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        expect(initialDefault, AppConstants.defaultApiBaseUrl);
      } else {
        expect(initialDefault, AppConstants.defaultWebOrDesktopApiBaseUrl);
      }

      // Persist a custom physical-device URL
      final saved = await client.setBaseUrl('192.168.1.50:8000/');
      expect(saved, 'http://192.168.1.50:8000');
      expect(await client.getBaseUrl(), 'http://192.168.1.50:8000');

      // Invalid URL throws FormatException
      expect(() => client.setBaseUrl('ftp://bad-scheme:8000'), throwsFormatException);

      // Reset restores default
      await client.resetBaseUrl();
      expect(await client.getBaseUrl(), ApiClient.platformDefaultBaseUrl);
    });

    test('ApiClient checkHealth hits /health and handles HTTP errors & timeouts safely', () async {
      final requestedPaths = <String>[];
      final healthyMock = MockClient((request) async {
        requestedPaths.add(request.url.path);
        return http.Response(
          jsonEncode({
            'status': 'healthy',
            'backend': 'active',
            'ai_model': 'Mindy Contextual Engine',
            'groq_configured': false,
            'gemini_configured': false,
            'fallback_enabled': true,
          }),
          200,
        );
      });

      final client = ApiClient(client: healthyMock);
      final health = await client.checkHealth();
      expect(requestedPaths, ['/health']);
      expect(health['status'], 'healthy');
      expect(health['backend'], 'active');

      // Server error maps to ApiFailure
      final errorClient = ApiClient(
        client: MockClient((_) async => http.Response('{"detail":"error"}', 500)),
      );
      expect(() => errorClient.checkHealth(), throwsA(isA<ApiFailure>()));

      // Timeout maps to NetworkFailure
      final timeoutClient = ApiClient(
        client: MockClient((_) async {
          await Future.delayed(const Duration(milliseconds: 200));
          return http.Response('{}', 200);
        }),
      );
      expect(
        () => timeoutClient.checkHealth(timeout: const Duration(milliseconds: 20)),
        throwsA(isA<NetworkFailure>()),
      );
    });

    test('FastApiDigitalTwinService reports healthy connection from /health and falls back offline', () async {
      final onlineApi = ApiClient(
        client: MockClient((request) async {
          expect(request.url.path, '/health');
          return http.Response(
            jsonEncode({
              'status': 'healthy',
              'backend': 'active',
              'ai_model': 'Groq (openai/gpt-oss-120b)',
            }),
            200,
          );
        }),
      );

      final onlineService = FastApiDigitalTwinService(apiClient: onlineApi);
      final onlineTwin = await onlineService.getTwinProfile('usr_1');
      expect(onlineTwin.isBackendConnected, true);
      expect(onlineTwin.syncStatus, contains('Groq'));

      final offlineApi = ApiClient(
        client: MockClient((_) async => throw Exception('Connection refused')),
      );
      final offlineService = FastApiDigitalTwinService(apiClient: offlineApi);
      final offlineTwin = await offlineService.getTwinProfile('usr_1');
      expect(offlineTwin.isBackendConnected, false);
      expect(offlineTwin.syncStatus, 'Offline Baseline');
    });

    test('GeminiAiService calls POST /api/chat with FastAPI CompanionChatRequest and parses suggested activity', () async {
      Map<String, dynamic>? capturedBody;
      String? capturedPath;

      final mockHttp = MockClient((request) async {
        capturedPath = request.url.path;
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'reply': 'Konjam relaxed ah irunga, oru breathing practice try pannalaama?',
            'suggested_activity': {
              'id': 'guided-breathing',
              'title': 'Bubble Breathing',
              'category': 'Calming Breathwork',
              'durationMinutes': 3,
              'icon': 'air',
            },
            'language': 'tanglish',
            'age_mode': 'adult',
            'crisis_support': false,
            'provider': 'contextual-engine',
          }),
          200,
        );
      });

      final apiClient = ApiClient(client: mockHttp);
      final aiService = GeminiAiService(client: mockHttp, apiClient: apiClient);

      final reply = await aiService.generateDetailedMindyResponse(
        userMessage: 'Romba stressed ah irukku',
        language: 'Tanglish',
        userName: 'Alex',
        history: [
          ChatMessage(
            id: 'msg_1',
            text: 'Vanakkam',
            isUser: true,
            timestamp: DateTime(2026, 12, 3, 19, 0),
          ),
        ],
      );

      expect(capturedPath, '/api/chat');
      expect(capturedBody?['language'], 'tanglish');
      expect(capturedBody?['user_name'], 'Alex');
      expect(capturedBody?['age_mode'], 'adult');
      expect((capturedBody?['messages'] as List).length, 2);
      expect(reply.reply, contains('breathing practice'));
      expect(reply.suggestedActivityId, 'guided-breathing');
      expect(reply.suggestedActivityTitle, 'Bubble Breathing');
      expect(reply.isCrisisAlert, false);
    });

    test('GeminiAiService falls back cleanly offline when FastAPI and Gemini are unavailable', () async {
      final offlineHttp = MockClient((_) async => throw TimeoutException('No host'));
      final apiClient = ApiClient(client: offlineHttp);
      final aiService = GeminiAiService(client: offlineHttp, apiClient: apiClient);

      final res = await aiService.generateDetailedMindyResponse(
        userMessage: 'I am feeling very stressed right now',
        language: 'Tamil (தமிழ்)',
        userName: 'Alex',
      );

      expect(res.provider, 'offline-fallback');
      expect(res.reply, isNotEmpty);
      expect(GeminiAiService.mapLanguageCode('Tamil (தமிழ்)'), 'ta');
    });

    test('ApiClient attaches Firebase ID token and preserves UTF-8 Tamil payloads without manual Gemini key', () async {
      String? capturedAuth;
      Map<String, dynamic>? capturedBody;

      final mockHttp = MockClient((request) async {
        capturedAuth = request.headers['Authorization'];
        capturedBody =
            jsonDecode(utf8.decode(request.bodyBytes)) as Map<String, dynamic>;
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'reply': 'வணக்கம்! இன்று உங்கள் மனநிலையைப் பகிரலாம்.',
            'provider': 'gemini',
            'crisis_support': false,
          })),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = ApiClient(
        client: mockHttp,
        authTokenProvider: () async => 'firebase-id-token-sample',
      );
      final aiService = GeminiAiService(client: mockHttp, apiClient: apiClient);

      expect(ApiClient.hasConfiguredProductionBackend, isFalse);

      final res = await aiService.generateDetailedMindyResponse(
        userMessage: 'மிண்டி, இன்று எப்படி இருக்கிறாய்?',
        language: 'Tamil',
        userName: 'Asha',
      );

      expect(capturedAuth, 'Bearer firebase-id-token-sample');
      expect(capturedBody?['language'], 'ta');
      expect(capturedBody?['language_label'], 'Tamil');
      expect(res.provider, 'fastapi-gemini');
      expect(res.reply, 'வணக்கம்! இன்று உங்கள் மனநிலையைப் பகிரலாம்.');
    });
  });
}
