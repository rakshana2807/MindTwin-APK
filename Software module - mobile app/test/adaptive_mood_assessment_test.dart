import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mindtwin_ai/features/mood_tracking/data/adaptive_mood_assessment_service.dart';
import 'package:mindtwin_ai/features/mood_tracking/domain/mood_assessment_models.dart';
import 'package:mindtwin_ai/features/mood_tracking/presentation/screens/mood_checkin_screen.dart';
import 'package:mindtwin_ai/features/mood_tracking/presentation/widgets/dynamic_interaction_widgets.dart';
import 'package:mindtwin_ai/services/ai/gemini_ai_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Adaptive AI Mood Assessment — All 8 Scenarios', () {
    test('1. Happy -> Personal achievement -> Pride -> Positive Gemini reflection',
        () async {
      int callCount = 0;
      final mockClient = MockClient((request) async {
        callCount++;
        final body = jsonDecode(utf8.decode(request.bodyBytes)) as Map;
        final prompt = body['contents'][0]['parts'][0]['text'].toString();
        expect(prompt, contains('Initial Mood: Happy'));

        if (callCount == 1) {
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'isComplete': false,
                          'question': 'What made you feel happy today?',
                          'answerType': 'visual_cards',
                          'options': [
                            'Family',
                            'Friends',
                            'Personal achievement',
                            'Something else'
                          ],
                          'category': 'positive_source',
                          'nextQuestionContext': 'Explore happiness source'
                        })
                      }
                    ]
                  }
                }
              ]
            }),
            200,
          );
        } else if (callCount == 2) {
          expect(prompt, contains('Personal achievement'));
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'isComplete': false,
                          'question':
                              'What achievement made you feel proud today?',
                          'answerType': 'text_input',
                          'options': [],
                          'category': 'achievement_detail',
                          'nextQuestionContext': 'Understand pride moment'
                        })
                      }
                    ]
                  }
                }
              ]
            }),
            200,
          );
        } else {
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'isComplete': true,
                          'primaryMood': 'Happy',
                          'secondaryMood': 'Proud',
                          'identifiedEmotions': ['Happy', 'Proud'],
                          'mainExperiences': ['Finished my project milestone'],
                          'emotionalSummary':
                              'You shared joy and pride around finishing your milestone.',
                          'mindyReflection':
                              'It is wonderful to celebrate your hard work today!',
                          'observations': ['Positive achievement reflection'],
                          'suggestions': ['Save a quick journal note'],
                          'recommendedActivityId': 'cloud-drawing',
                          'recommendedActivityTitle': 'Cloud Drawing',
                          'suggestedStressLevel': 2
                        })
                      }
                    ]
                  }
                }
              ]
            }),
            200,
          );
        }
      });

      final gemini = GeminiAiService(client: mockClient);
      await gemini.setApiKey('test-key');
      final service =
          AdaptiveMoodAssessmentService(client: mockClient, geminiService: gemini);

      final s1 = await service.nextStep(
        initialMood: 'Happy',
        history: const [],
        latestAnswer: 'Happy',
      );
      expect(s1.isComplete, isFalse);
      expect(s1.nextQuestion!.question, 'What made you feel happy today?');

      final h1 = [
        AssessmentTurn(
          question: s1.nextQuestion!.question,
          answer: 'Personal achievement',
          answerType: s1.nextQuestion!.answerType,
          category: s1.nextQuestion!.category,
        ),
      ];
      final s2 = await service.nextStep(
        initialMood: 'Happy',
        history: h1,
        latestAnswer: 'Personal achievement',
      );
      expect(s2.nextQuestion!.question,
          'What achievement made you feel proud today?');

      final h2 = [
        ...h1,
        AssessmentTurn(
          question: s2.nextQuestion!.question,
          answer: 'Finished my project milestone',
          answerType: s2.nextQuestion!.answerType,
          category: s2.nextQuestion!.category,
        ),
      ];
      final s3 = await service.nextStep(
        initialMood: 'Happy',
        history: h2,
        latestAnswer: 'Finished my project milestone',
      );
      expect(s3.isComplete, isTrue);
      expect(s3.reflection!.primaryMood, 'Happy');
      expect(s3.reflection!.secondaryMood, 'Proud');
      expect(s3.reflection!.isFallback, isFalse);
    });

    test('2-7. Offline fallback branches adapt cleanly for Sad, Anxious, Tired, Calm & Mixed Emotions',
        () async {
      final service = AdaptiveMoodAssessmentService();

      // 2. Sad -> Studies -> Academic pressure
      final sad1 = await service.nextStep(
        initialMood: 'Sad',
        history: const [],
        latestAnswer: 'Sad',
      );
      expect(sad1.nextQuestion!.question, contains('sad'));
      final sad2 = await service.nextStep(
        initialMood: 'Sad',
        history: [
          AssessmentTurn(
            question: sad1.nextQuestion!.question,
            answer: 'Studies or work',
            answerType: sad1.nextQuestion!.answerType,
            category: sad1.nextQuestion!.category,
          ),
        ],
        latestAnswer: 'Studies or work',
      );
      expect(sad2.nextQuestion!.question.toLowerCase(), contains('workload'));

      // 3. Anxious -> Future uncertainty
      final anx1 = await service.nextStep(
        initialMood: 'Anxious',
        history: const [],
        latestAnswer: 'Anxious',
      );
      final anx2 = await service.nextStep(
        initialMood: 'Anxious',
        history: [
          AssessmentTurn(
            question: anx1.nextQuestion!.question,
            answer: 'Future plans',
            answerType: anx1.nextQuestion!.answerType,
            category: anx1.nextQuestion!.category,
          ),
        ],
        latestAnswer: 'Future plans',
      );
      expect(anx2.nextQuestion!.question.toLowerCase(), contains('future'));

      // 4. Tired -> Mental exhaustion -> Rest-related follow-up
      final tired1 = await service.nextStep(
        initialMood: 'Tired',
        history: const [],
        latestAnswer: 'Tired',
      );
      final tired2 = await service.nextStep(
        initialMood: 'Tired',
        history: [
          AssessmentTurn(
            question: tired1.nextQuestion!.question,
            answer: 'More mental',
            answerType: tired1.nextQuestion!.answerType,
            category: tired1.nextQuestion!.category,
          ),
        ],
        latestAnswer: 'More mental',
      );
      expect(tired2.nextQuestion!.question.toLowerCase(), contains('mind'));

      // 5. Calm -> Positive daily anchor
      final calm1 = await service.nextStep(
        initialMood: 'Calm',
        history: const [],
        latestAnswer: 'Calm',
      );
      expect(calm1.nextQuestion!.answerType,
          AssessmentAnswerType.activityIllustration);

      // 6. Initial Happy -> Later reports feeling worried -> Mixed emotions
      final happy1 = await service.nextStep(
        initialMood: 'Happy',
        history: const [],
        latestAnswer: 'Happy',
      );
      final mixed = await service.nextStep(
        initialMood: 'Happy',
        history: [
          AssessmentTurn(
            question: happy1.nextQuestion!.question,
            answer: 'Friends — but worried about tomorrow exam',
            answerType: happy1.nextQuestion!.answerType,
            category: happy1.nextQuestion!.category,
          ),
        ],
        latestAnswer: 'Friends — but worried about tomorrow exam',
      );
      expect(mixed.nextQuestion!.category, 'mixed_emotions');
      expect(mixed.nextQuestion!.answerType, AssessmentAnswerType.emotionWheel);
    });

    testWidgets('8. User selects 3D emotion, skips question, and finishes to reflection view',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: MoodCheckinScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('How are you feeling right now?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('emotion_orb_Happy')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('What made you feel happy today?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('skip_assessment_question_btn')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      await tester.tap(find.byKey(const Key('finish_assessment_early_btn')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Your Wellness Reflection'), findsOneWidget);
      expect(find.text('You Reported: Happy'), findsOneWidget);
      expect(find.text('Save Check-in'), findsOneWidget);
      expect(find.text('Return to Dashboard'), findsOneWidget);
      expect(
        find.text('This is an emotional wellness reflection, not a medical diagnosis.'),
        findsOneWidget,
      );
    });

    test('9. Parses all 9 supported answerType values, allowVoice, allowSkip & keeps fallback questions short',
        () async {
      final supportedTypes = [
        'text',
        'voice',
        'emoji',
        'slider',
        'visual_cards',
        'yes_no',
        'timeline',
        'emotion_wheel',
        'interactive_3d',
      ];
      for (final t in supportedTypes) {
        final parsed = AssessmentAnswerType.fromRaw(t);
        expect(parsed, isA<AssessmentAnswerType>());
      }
      expect(AssessmentAnswerType.fromRaw('voice'), AssessmentAnswerType.voice);
      expect(AssessmentAnswerType.fromRaw('interactive_3d'),
          AssessmentAnswerType.emotion3d);
      expect(AssessmentAnswerType.fromRaw('yes_no'),
          AssessmentAnswerType.yesNoNotSure);

      // Verify Gemini response with allowVoice & allowSkip
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'question': 'Want to talk about it?',
                        'answerType': 'voice',
                        'options': [],
                        'allowVoice': true,
                        'allowSkip': false,
                        'isComplete': false,
                      })
                    }
                  ]
                }
              }
            ]
          }),
          200,
        );
      });
      final gemini = GeminiAiService(client: mockClient);
      await gemini.setApiKey('test-key');
      final service =
          AdaptiveMoodAssessmentService(client: mockClient, geminiService: gemini);
      final step = await service.nextStep(
        initialMood: 'Sad',
        history: const [],
        latestAnswer: 'Sad',
      );
      expect(step.isComplete, isFalse);
      expect(step.nextQuestion!.answerType, AssessmentAnswerType.voice);
      expect(step.nextQuestion!.allowVoice, isTrue);
      expect(step.nextQuestion!.allowSkip, isFalse);
      expect(step.nextQuestion!.question.split(' ').length, lessThanOrEqualTo(12));

      // Verify offline fallback first questions are short (<= 12 words)
      final offlineService = AdaptiveMoodAssessmentService();
      for (final mood in ['Happy', 'Sad', 'Anxious', 'Angry', 'Calm', 'Tired', 'Not sure']) {
        final s = await offlineService.nextStep(
          initialMood: mood,
          history: const [],
          latestAnswer: mood,
        );
        expect(s.nextQuestion!.question.split(RegExp(r'\s+')).length,
            lessThanOrEqualTo(12),
            reason: 'Question for $mood should be concise');
      }
    });

    testWidgets('10. DynamicAnswerRenderer renders genuinely distinct interaction widgets',
        (tester) async {
      const types = [
        'EMOTION_ORB',
        'EMOTION_WHEEL',
        'INTENSITY_DIAL',
        'VISUAL_SCENE_SELECTION',
        'INTERACTIVE_TIMELINE',
        'SWIPE_CARDS',
        'ACTIVITY_SELECTION',
        'VOICE_RESPONSE',
        'TEXT_RESPONSE',
        'QUICK_CHOICE',
      ];
      for (final t in types) {
        final parsed = AssessmentAnswerType.fromRaw(t);
        expect(parsed.wireValue, isNotEmpty);
      }

      // 1) INTENSITY_DIAL
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DynamicAnswerRenderer(
              question: const AdaptiveQuestion(
                question: 'How strong is this feeling?',
                answerType: AssessmentAnswerType.intensitySlider,
                options: ['1', '10'],
                category: 'intensity',
                nextQuestionContext: 'test',
              ),
              isLoading: false,
              onSubmitAnswer: (_) {},
              onSkipQuestion: () {},
            ),
          ),
        ),
      );
      expect(find.text('Drag around the dial (1–10)'), findsOneWidget);
      expect(find.text('Confirm Intensity (5/10)'), findsOneWidget);

      // 2) EMOTION_WHEEL
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DynamicAnswerRenderer(
              question: const AdaptiveQuestion(
                question: 'What describes your feelings best?',
                answerType: AssessmentAnswerType.emotionWheel,
                options: ['Hopeful', 'Worried', 'Calm'],
                category: 'wheel',
                nextQuestionContext: 'test',
              ),
              isLoading: false,
              onSubmitAnswer: (_) {},
              onSkipQuestion: () {},
            ),
          ),
        ),
      );
      expect(find.text('Spin the wheel or tap a slice'), findsOneWidget);

      // 3) INTERACTIVE_TIMELINE
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DynamicAnswerRenderer(
              question: const AdaptiveQuestion(
                question: 'When did you feel this way?',
                answerType: AssessmentAnswerType.timeline,
                options: ['Morning', 'Afternoon', 'Evening', 'Night'],
                category: 'timeline',
                nextQuestionContext: 'test',
              ),
              isLoading: false,
              onSubmitAnswer: (_) {},
              onSkipQuestion: () {},
            ),
          ),
        ),
      );
      expect(find.text('Select "Morning"'), findsOneWidget);

      // 4) ACTIVITY_SELECTION
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DynamicAnswerRenderer(
              question: const AdaptiveQuestion(
                question: 'What would help right now?',
                answerType: AssessmentAnswerType.activityIllustration,
                options: ['Music', 'Nature', 'Rest'],
                category: 'activity',
                nextQuestionContext: 'test',
              ),
              isLoading: false,
              onSubmitAnswer: (_) {},
              onSkipQuestion: () {},
            ),
          ),
        ),
      );
      expect(find.text('Tap an activity object'), findsOneWidget);
    });
  });
}
