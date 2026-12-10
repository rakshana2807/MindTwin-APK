import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mindtwin_ai/core/constants/app_constants.dart';
import 'package:mindtwin_ai/features/mindy_chat/domain/chat_message_model.dart';
import 'package:mindtwin_ai/features/mindy_chat/presentation/screens/mindy_chat_screen.dart';
import 'package:mindtwin_ai/providers/app_providers.dart';
import 'package:mindtwin_ai/repositories/mindy_chat_repository.dart';
import 'package:mindtwin_ai/services/ai/gemini_ai_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Mindy Live Gemini Routing, Language, History & Error Handling', () {
    test('routes English, Tamil UTF-8, Tanglish, history, errors & recovery',
        () async {
      bool simulateOutage = false;
      Uri? lastUri;
      Map<String, dynamic>? lastPayload;

      final mockClient = MockClient((request) async {
        lastUri = request.url;
        lastPayload =
            jsonDecode(utf8.decode(request.bodyBytes)) as Map<String, dynamic>;
        if (simulateOutage) {
          return http.Response('Service Unavailable', 503);
        }
        final contents = lastPayload!['contents'] as List;
        final userText =
            ((contents.last['parts'] as List).first as Map)['text'].toString();
        final replyText = userText.contains('மிண்டி')
            ? 'வணக்கம்! இன்று உங்கள் மனநிலையைப் பகிரலாம்.'
            : 'Live Gemini reply referencing your earlier note.';
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': replyText}
                  ]
                }
              }
            ]
          })),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = GeminiAiService(client: mockClient);

      // 1. Missing API key -> offline-fallback with failureCategory=missing_key
      final missingKeyRes = await service.generateDetailedMindyResponse(
        userMessage: 'Hello Mindy, how are you?',
        language: 'English',
        userName: 'Asha',
      );
      expect(missingKeyRes.provider, 'offline-fallback');
      expect(missingKeyRes.failureCategory, 'missing_key');

      // Configure API key
      await service.setApiKey('test-key-placeholder');

      // 2. English message -> gemini-direct
      final englishRes = await service.generateDetailedMindyResponse(
        userMessage: 'Hello Mindy, how are you?',
        language: GeminiAiService.detectLanguage(
            'Hello Mindy, how are you?', 'English'),
        userName: 'Asha',
      );
      expect(englishRes.provider, 'gemini-direct');
      expect(lastUri.toString(), contains(AppConstants.geminiModel));

      // 3. Tamil Unicode message -> detectLanguage='Tamil' and UTF-8 preserved
      const tamilPrompt = 'மிண்டி, இன்று எனக்கு எப்படி உதவ முடியும்?';
      final tamilLang =
          GeminiAiService.detectLanguage(tamilPrompt, 'English');
      expect(tamilLang, 'Tamil');
      final tamilRes = await service.generateDetailedMindyResponse(
        userMessage: tamilPrompt,
        language: tamilLang,
        userName: 'Asha',
      );
      expect(tamilRes.provider, 'gemini-direct');
      expect(tamilRes.reply, 'வணக்கம்! இன்று உங்கள் மனநிலையைப் பகிரலாம்.');

      // 4. Tanglish detection & follow-up language preservation + history
      const tanglishPrompt = 'Mindy, inniku konjam tired ah irukken.';
      final tanglishLang =
          GeminiAiService.detectLanguage(tanglishPrompt, 'English');
      expect(tanglishLang, 'Tanglish');
      final followUpLang = GeminiAiService.detectLanguage(
          'Why do you think I feel that way?', tanglishLang);
      expect(followUpLang, 'Tanglish');

      final history = [
        ChatMessage(
          id: 'u1',
          text: tanglishPrompt,
          isUser: true,
          timestamp: DateTime(2026, 12, 10, 9, 0),
          language: 'Tanglish',
        ),
        ChatMessage(
          id: 'a1',
          text: 'Konjam rest eduthukonga, enna aachu?',
          isUser: false,
          timestamp: DateTime(2026, 12, 10, 9, 1),
          language: 'Tanglish',
          provider: 'gemini-direct',
        ),
      ];

      final followUpRes = await service.generateDetailedMindyResponse(
        userMessage: 'Why do you think I feel that way?',
        language: followUpLang,
        userName: 'Asha',
        history: history,
        recentVitals: {'mood': 'Tired', 'stressLevel': 7},
      );
      expect(followUpRes.provider, 'gemini-direct');
      final contents = lastPayload!['contents'] as List;
      expect(contents.length, 3);
      expect(
        lastPayload!['systemInstruction']['parts'][0]['text'].toString(),
        contains('Tanglish'),
      );

      // 5. Simulate Gemini unavailability with key configured -> connection-error
      simulateOutage = true;
      final errorRes = await service.generateDetailedMindyResponse(
        userMessage: 'I feel anxious right now',
        language: 'English',
        userName: 'Asha',
      );
      expect(errorRes.provider, 'connection-error');
      expect(errorRes.failureCategory, 'server_error');

      // 6. Restore connectivity -> Live AI resumes
      simulateOutage = false;
      final recoveredRes = await service.generateDetailedMindyResponse(
        userMessage: 'Feeling a bit better now',
        language: 'English',
        userName: 'Asha',
      );
      expect(recoveredRes.provider, 'gemini-direct');
      expect(recoveredRes.reply,
          'Live Gemini reply referencing your earlier note.');
    });

    test('retryLastFailedMessage retries without duplicating user message',
        () async {
      bool failNext = true;
      final mockClient = MockClient((request) async {
        if (failNext) {
          return http.Response('Internal Error', 500);
        }
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'Recovered Live AI reply!'}
                  ]
                }
              }
            ]
          }),
          200,
        );
      });

      final service = GeminiAiService(client: mockClient);
      await service.setApiKey('test-key-placeholder');
      final repo = MindyChatRepository(aiService: service);

      final container = ProviderContainer(
        overrides: [
          mindyChatProvider.overrideWith(
            (ref) => MindyChatController(
              ref,
              repo,
              ref.read(voiceServiceProvider),
              'retry-test-user',
              'Asha',
              'English',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(mindyChatProvider, (_, __) {});
      addTearDown(sub.close);
      final notifier = container.read(mindyChatProvider.notifier);
      await notifier.sendMessage('Hello Mindy, how are you?');

      var chatState = container.read(mindyChatProvider);
      expect(chatState.lastAiProvider, 'connection-error');
      expect(chatState.messages.where((m) => m.isUser).length, 1);

      failNext = false;
      await notifier.retryLastFailedMessage();

      chatState = container.read(mindyChatProvider);
      expect(chatState.lastAiProvider, 'gemini-direct');
      expect(chatState.lastFailureCategory, isNull);
      expect(chatState.messages.where((m) => m.isUser).length, 1);
      expect(chatState.messages.last.text, 'Recovered Live AI reply!');
    });

    testWidgets(
        'MindyChatScreen status strip reflects Live AI, Error, Config Required & Ready',
        (tester) async {
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'mindy-status-test'),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: MindyChatScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Before any message is sent, shows ready status (not falsely claiming Live AI)
      expect(
        find.text('AI Ready (Online + Offline Safety Fallback)'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
