import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/constants/app_constants.dart';
import '../../../services/ai/gemini_ai_service.dart';
import '../domain/mood_assessment_models.dart';

class AdaptiveMoodAssessmentService {
  static const int maxFollowUpQuestions = 6;
  static const int targetMinQuestions = 3;

  final http.Client _client;
  final GeminiAiService _geminiService;

  AdaptiveMoodAssessmentService({
    http.Client? client,
    GeminiAiService? geminiService,
  })  : _client = client ?? http.Client(),
        _geminiService = geminiService ?? GeminiAiService(client: client);

  /// Generates the next context-aware question or final reflection based on
  /// [initialMood], the complete [history], and the [latestAnswer].
  Future<AdaptiveAssessmentStep> nextStep({
    required String initialMood,
    required List<AssessmentTurn> history,
    required String latestAnswer,
    String? userName,
  }) async {
    if (history.length >= maxFollowUpQuestions) {
      final reflection = await completeAssessment(
        initialMood: initialMood,
        history: history,
        userName: userName,
      );
      return AdaptiveAssessmentStep.complete(reflection);
    }

    final apiKey = await _geminiService.getApiKey();
    if (apiKey != null && apiKey.trim().isNotEmpty) {
      final aiStep = await _requestGeminiStep(
        apiKey: apiKey.trim(),
        initialMood: initialMood,
        history: history,
        latestAnswer: latestAnswer,
        userName: userName,
      );
      if (aiStep != null) {
        return aiStep;
      }
    }

    return _contextualFallbackStep(
      initialMood: initialMood,
      history: history,
      latestAnswer: latestAnswer,
    );
  }

  /// Generates the final emotional reflection (used when completing naturally
  /// or when the user skips/finishes early).
  Future<AssessmentReflection> completeAssessment({
    required String initialMood,
    required List<AssessmentTurn> history,
    String? userName,
  }) async {
    final apiKey = await _geminiService.getApiKey();
    if (apiKey != null && apiKey.trim().isNotEmpty) {
      final aiStep = await _requestGeminiStep(
        apiKey: apiKey.trim(),
        initialMood: initialMood,
        history: history,
        latestAnswer: history.isNotEmpty ? history.last.answer : initialMood,
        userName: userName,
        forceComplete: true,
      );
      if (aiStep != null && aiStep.isComplete && aiStep.reflection != null) {
        return aiStep.reflection!;
      }
    }

    return _buildFallbackReflection(
      initialMood: initialMood,
      history: history,
    );
  }

  Future<AdaptiveAssessmentStep?> _requestGeminiStep({
    required String apiKey,
    required String initialMood,
    required List<AssessmentTurn> history,
    required String latestAnswer,
    String? userName,
    bool forceComplete = false,
  }) async {
    final previousQuestions = history.map((t) => t.question).toList();
    final prompt = _buildGeminiPrompt(
      initialMood: initialMood,
      history: history,
      latestAnswer: latestAnswer,
      userName: userName,
      forceComplete: forceComplete,
    );

    for (final model in AppConstants.geminiFallbackModels) {
      try {
        final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
        );
        final response = await _client
            .post(
              url,
              headers: {'Content-Type': 'application/json; charset=utf-8'},
              body: utf8.encode(jsonEncode({
                'contents': [
                  {
                    'role': 'user',
                    'parts': [
                      {'text': prompt}
                    ],
                  }
                ],
                'generationConfig': {
                  'temperature': 0.6,
                  'maxOutputTokens': 1200,
                  'responseMimeType': 'application/json',
                },
              })),
            )
            .timeout(const Duration(seconds: 18));

        if (response.statusCode == 200) {
          final bodyStr =
              utf8.decode(response.bodyBytes, allowMalformed: true);
          final outer = jsonDecode(bodyStr);
          final parts = outer['candidates']?[0]?['content']?['parts'] as List?;
          final rawText = parts
              ?.map((p) => p is Map ? (p['text']?.toString() ?? '') : '')
              .join()
              .trim();
          if (rawText == null || rawText.isEmpty) continue;

          final parsed = _parseAndValidateJson(
            rawText: rawText,
            initialMood: initialMood,
            previousQuestions: previousQuestions,
            history: history,
            forceComplete: forceComplete,
          );
          if (parsed != null) return parsed;
        } else if (response.statusCode == 401 ||
            response.statusCode == 403 ||
            response.statusCode == 429) {
          break;
        }
      } catch (e) {
        debugPrint('[AdaptiveMood] model=$model fallback reason=${e.runtimeType}');
      }
    }
    return null;
  }

  String _buildGeminiPrompt({
    required String initialMood,
    required List<AssessmentTurn> history,
    required String latestAnswer,
    String? userName,
    required bool forceComplete,
  }) {
    final historyJson = jsonEncode(history.map((t) => t.toMap()).toList());
    final canComplete = history.length >= targetMinQuestions;
    final usedTypes = history.map((t) => t.answerType.wireValue).join(', ');
    return '''
You are Mindy, a warm, natural friend in MindTwin AI.
Have a brief, natural check-in (NOT a survey or medical exam).

User: ${(userName != null && userName.trim().isNotEmpty) ? userName.trim() : 'Friend'}
Initial Mood: $initialMood
Turns So Far: ${history.length} (target 3-5, max $maxFollowUpQuestions)
Input Types Already Used: ${usedTypes.isEmpty ? 'none' : usedTypes}
History: $historyJson
Latest Answer: $latestAnswer

Strict Conversation Rules:
1. Ask ONLY ONE short question (strictly 4-12 words).
2. NO long intros, NO sympathy speeches, NO repeating what the user already said.
3. Sound like a caring friend, not a survey (e.g. "What's making you sad?", "Did it affect your whole day?", "How long have you felt this way?", "Want to talk about it?").
4. NEVER repeat or rephrase a previous question.
5. Adapt to mixed emotions, skips, or "Not sure" gently.
6. VARY answerType! Do NOT use the same card list for every question. Choose the best interaction mechanism from:
   - "VISUAL_SCENE_SELECTION": illustrated life scenes ("What made you happy today?")
   - "INTENSITY_DIAL": circular 1-10 dial ("How strong is this feeling?")
   - "EMOTION_WHEEL": rotatable emotion wheel ("What describes your feelings best?")
   - "INTERACTIVE_TIMELINE": day sky-arc Morning/Afternoon/Evening/Night ("When did you start feeling this way?")
   - "SWIPE_CARDS": swipeable experience cards ("Is it physical or mental?")
   - "ACTIVITY_SELECTION": animated activity pods ("What would help right now?")
   - "EMOTION_ORB": floating 3D emotion orbs
   - "QUICK_CHOICE": Yes / No / Not sure ("Would you like to talk about it?")
   - "VOICE_RESPONSE": optional voice or text ("Want to talk about it?")
   - "TEXT_RESPONSE": short open text ("What's making you sad?")
7. ${forceComplete ? 'You MUST return isComplete: true now.' : (canComplete ? 'Return isComplete: true if you have enough context, otherwise ask one more short question.' : 'Return isComplete: false and ask one short follow-up question.')}

Return ONLY valid JSON:

When isComplete is false:
{
  "question": "Short natural question?",
  "answerType": "text",
  "options": [],
  "allowVoice": true,
  "allowSkip": true,
  "isComplete": false,
  "category": "short_snake_case",
  "nextQuestionContext": "Brief reason"
}

When isComplete is true:
{
  "isComplete": true,
  "primaryMood": "Calm|Happy|Sad|Anxious|Stressed|Neutral|Tired|Angry|Confused|Excited",
  "secondaryMood": "Optional secondary feeling or null",
  "identifiedEmotions": ["Emotion 1", "Emotion 2"],
  "mainExperiences": ["Brief experience 1", "Brief experience 2"],
  "emotionalSummary": "Non-diagnostic 1-2 sentence summary grounded in what the user shared.",
  "mindyReflection": "Warm, brief 1-2 sentence reflection from Mindy.",
  "observations": ["Observation 1"],
  "suggestions": ["Gentle step 1"],
  "recommendedActivityId": "calm-flow|focus-meditation|reflective-journaling|constructive-reframe|mindful-bubble-pop|cloud-drawing",
  "recommendedActivityTitle": "Calm Flow",
  "suggestedStressLevel": 4
}
''';
  }

  AdaptiveAssessmentStep? _parseAndValidateJson({
    required String rawText,
    required String initialMood,
    required List<String> previousQuestions,
    required List<AssessmentTurn> history,
    required bool forceComplete,
  }) {
    try {
      var cleaned = rawText.trim();
      if (cleaned.startsWith('```')) {
        cleaned = cleaned
            .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
            .replaceFirst(RegExp(r'\s*```$'), '')
            .trim();
      }
      final map = jsonDecode(cleaned);
      if (map is! Map<String, dynamic>) return null;

      final isComplete = forceComplete || map['isComplete'] == true;
      if (isComplete) {
        final primary = (map['primaryMood']?.toString().trim().isNotEmpty ?? false)
            ? map['primaryMood'].toString().trim()
            : initialMood;
        final secondary = map['secondaryMood']?.toString().trim();
        final identified = _stringList(map['identifiedEmotions']);
        final experiences = _stringList(map['mainExperiences']);
        final summary = map['emotionalSummary']?.toString().trim() ?? '';
        final reflection = map['mindyReflection']?.toString().trim() ?? '';
        if (summary.isEmpty || reflection.isEmpty) return null;

        final actId = map['recommendedActivityId']?.toString().trim();
        final actTitle = map['recommendedActivityTitle']?.toString().trim();
        final stress =
            (map['suggestedStressLevel'] as num?)?.toInt().clamp(1, 10) ??
                _estimateStress(initialMood, history);

        return AdaptiveAssessmentStep.complete(
          AssessmentReflection(
            initialMood: initialMood,
            primaryMood: primary,
            secondaryMood:
                (secondary == null || secondary.isEmpty || secondary == 'null')
                    ? null
                    : secondary,
            identifiedEmotions:
                identified.isNotEmpty ? identified : [primary],
            mainExperiences: experiences.isNotEmpty
                ? experiences
                : _extractExperiences(history),
            emotionalSummary: summary,
            mindyReflection: reflection,
            observations: _stringList(map['observations']),
            suggestions: _stringList(map['suggestions']),
            recommendedActivityId:
                (actId != null && actId.isNotEmpty) ? actId : 'calm-flow',
            recommendedActivityTitle:
                (actTitle != null && actTitle.isNotEmpty)
                    ? actTitle
                    : 'Calm Flow',
            suggestedStressLevel: stress,
            isFallback: false,
          ),
        );
      }

      final question = map['question']?.toString().trim() ?? '';
      if (question.isEmpty || _isDuplicateQuestion(question, previousQuestions)) {
        return null;
      }
      final answerType =
          AssessmentAnswerType.fromRaw(map['answerType']?.toString());
      var options = _stringList(map['options']);
      if (options.isEmpty &&
          answerType != AssessmentAnswerType.textInput &&
          answerType != AssessmentAnswerType.voice &&
          answerType != AssessmentAnswerType.intensitySlider) {
        if (answerType == AssessmentAnswerType.yesNoNotSure) {
          options = const ['Yes', 'No', 'Not sure'];
        } else if (answerType == AssessmentAnswerType.emotion3d) {
          options = const ['Peace', 'Worry', 'Hope', 'Tired', 'Joy'];
        } else if (answerType == AssessmentAnswerType.timeline) {
          options = const ['Just now', 'Since morning', 'Afternoon', 'All day'];
        } else if (answerType == AssessmentAnswerType.emoji) {
          options = const ['😊 Light', '😌 Calm', '😔 Heavy', '😟 Tense', '😴 Low'];
        } else if (answerType == AssessmentAnswerType.emotionWheel) {
          options = const ['Hopeful', 'Worried', 'Calm', 'Overwhelmed', 'Grateful', 'Uncertain'];
        } else {
          options = const ['Work or studies', 'People', 'Myself', 'Not sure'];
        }
      }

      final allowVoice =
          map['allowVoice'] is bool ? map['allowVoice'] as bool : true;
      final allowSkip =
          map['allowSkip'] is bool ? map['allowSkip'] as bool : true;

      return AdaptiveAssessmentStep.question(
        AdaptiveQuestion(
          question: question,
          answerType: answerType,
          options: options,
          category: map['category']?.toString().trim() ?? 'adaptive_checkin',
          nextQuestionContext:
              map['nextQuestionContext']?.toString().trim() ?? '',
          allowVoice: allowVoice,
          allowSkip: allowSkip,
          isFallback: false,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  static bool isDuplicateQuestion(
      String candidate, List<String> previousQuestions) {
    return _isDuplicateQuestion(candidate, previousQuestions);
  }

  static bool _isDuplicateQuestion(
      String candidate, List<String> previousQuestions) {
    final norm = _normalize(candidate);
    if (norm.isEmpty) return true;
    for (final prev in previousQuestions) {
      if (_normalize(prev) == norm) return true;
    }
    return false;
  }

  static String _normalize(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();

  static List<String> _stringList(dynamic val) {
    if (val is! List) return const [];
    return val
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// Context-aware branching fallback engine when Gemini is unavailable.
  /// Tracks conversation history & adapts to mixed emotions, skips, and branches.
  AdaptiveAssessmentStep _contextualFallbackStep({
    required String initialMood,
    required List<AssessmentTurn> history,
    required String latestAnswer,
  }) {
    final asked = history.map((h) => h.question).toList();
    final lowerAns = latestAnswer.toLowerCase();
    final lowerMood = initialMood.toLowerCase();
    final answeredCount = history.where((h) => !h.skipped).length;

    // Detect mixed-emotion pivot (e.g. started Happy/Calm, now mentions worry/stress/sad)
    final signalsWorryOrStress = RegExp(
      r'\b(worr|anxi|stress|overwhelm|nervous|scared|exam|deadline|pressure|tired|exhaust|sad|lonely)\b',
    ).hasMatch(lowerAns);
    final startedPositive =
        lowerMood == 'happy' || lowerMood == 'calm' || lowerMood == 'excited';

    if (history.length >= 4 ||
        (history.length >= 3 && answeredCount >= 3 && !signalsWorryOrStress)) {
      return AdaptiveAssessmentStep.complete(
        _buildFallbackReflection(initialMood: initialMood, history: history),
      );
    }

    AdaptiveQuestion pickUnique(List<AdaptiveQuestion> candidates) {
      for (final q in candidates) {
        if (!_isDuplicateQuestion(q.question, asked)) return q;
      }
      return const AdaptiveQuestion(
        question: 'Anything else on your mind?',
        answerType: AssessmentAnswerType.voice,
        options: [],
        category: 'open_reflection',
        nextQuestionContext: 'Allow optional voice or text expression',
        allowVoice: true,
        allowSkip: true,
        isFallback: true,
      );
    }

    if (startedPositive && signalsWorryOrStress) {
      return AdaptiveAssessmentStep.question(
        pickUnique(const [
          AdaptiveQuestion(
            question: 'Which other feelings are showing up?',
            answerType: AssessmentAnswerType.emotionWheel,
            options: ['Hopeful', 'Worried', 'Overwhelmed', 'Grateful', 'Uncertain'],
            category: 'mixed_emotions',
            nextQuestionContext: 'Acknowledge mixed emotions without forcing positivity',
            isFallback: true,
          ),
          AdaptiveQuestion(
            question: 'How intense is that worry right now?',
            answerType: AssessmentAnswerType.intensitySlider,
            options: ['1', '10'],
            category: 'worry_intensity',
            nextQuestionContext: 'Gauge intensity of emerging worry',
            isFallback: true,
          ),
        ]),
      );
    }

    // Turn 0: First follow-up right after selecting initial mood
    if (history.isEmpty) {
      if (lowerMood == 'happy' || lowerMood == 'excited') {
        return const AdaptiveAssessmentStep.question(
          AdaptiveQuestion(
            question: 'What made you feel happy today?',
            answerType: AssessmentAnswerType.visualCards,
            options: [
              'Family',
              'Friends',
              'Personal achievement',
              'Something unexpected',
              'Something else',
            ],
            category: 'positive_source',
            nextQuestionContext: 'Explore the source of positive mood',
            isFallback: true,
          ),
        );
      }
      if (lowerMood == 'sad') {
        return const AdaptiveAssessmentStep.question(
          AdaptiveQuestion(
            question: "What's making you sad?",
            answerType: AssessmentAnswerType.textInput,
            options: [
              'Studies or work',
              'Missing someone',
              'Relationship issue',
              "I don't know",
            ],
            category: 'sadness_context',
            nextQuestionContext: 'Gently identify context behind sadness',
            allowVoice: true,
            allowSkip: true,
            isFallback: true,
          ),
        );
      }
      if (lowerMood == 'anxious' || lowerMood == 'confused') {
        return const AdaptiveAssessmentStep.question(
          AdaptiveQuestion(
            question: "What's worrying you?",
            answerType: AssessmentAnswerType.textInput,
            options: [
              'Studies or exams',
              'Future plans',
              'Relationships',
              'Not sure',
            ],
            category: 'anxiety_source',
            nextQuestionContext: 'Explore source of worry or confusion',
            allowVoice: true,
            allowSkip: true,
            isFallback: true,
          ),
        );
      }
      if (lowerMood == 'tired') {
        return const AdaptiveAssessmentStep.question(
          AdaptiveQuestion(
            question: 'Is it physical or mental?',
            answerType: AssessmentAnswerType.swipeCards,
            options: [
              'More physical',
              'More mental',
              'Both',
              'Not sure',
            ],
            category: 'fatigue_type',
            nextQuestionContext: 'Distinguish physical vs mental exhaustion',
            isFallback: true,
          ),
        );
      }
      if (lowerMood == 'calm') {
        return const AdaptiveAssessmentStep.question(
          AdaptiveQuestion(
            question: 'What helped you feel calm today?',
            answerType: AssessmentAnswerType.activityIllustration,
            options: [
              'Quiet rest or sleep',
              'Time with loved ones',
              'Walk or movement',
              'Mindful breathing',
              'Just a peaceful day',
            ],
            category: 'calm_anchor',
            nextQuestionContext: 'Identify positive grounding anchor',
            isFallback: true,
          ),
        );
      }
      if (lowerMood == 'angry') {
        return const AdaptiveAssessmentStep.question(
          AdaptiveQuestion(
            question: 'Did something trigger this?',
            answerType: AssessmentAnswerType.yesNoNotSure,
            options: ['Yes', 'No', 'Not sure'],
            category: 'anger_trigger',
            nextQuestionContext: 'Check for specific frustration trigger',
            isFallback: true,
          ),
        );
      }
      // Not sure
      return const AdaptiveAssessmentStep.question(
        AdaptiveQuestion(
          question: 'When did you start feeling this way?',
          answerType: AssessmentAnswerType.timeline,
          options: [
            'Just now',
            'Since morning',
            'This afternoon',
            'This evening',
            'All day',
          ],
          category: 'timeline_check',
          nextQuestionContext: 'Gently anchor ambiguous feelings in time',
          isFallback: true,
        ),
      );
    }

    // Subsequent branching turns based on latestAnswer
    if (lowerAns.contains('friend')) {
      return AdaptiveAssessmentStep.question(
        pickUnique(const [
          AdaptiveQuestion(
            question: 'Did you spend quality time together?',
            answerType: AssessmentAnswerType.yesNoNotSure,
            options: ['Yes', 'No', 'Not sure'],
            category: 'social_connection',
            nextQuestionContext: 'Follow up on friend interaction',
            isFallback: true,
          ),
          AdaptiveQuestion(
            question: 'What was your favourite moment?',
            answerType: AssessmentAnswerType.voice,
            options: [],
            category: 'favourite_moment',
            nextQuestionContext: 'Capture positive social memory',
            allowVoice: true,
            isFallback: true,
          ),
        ]),
      );
    }

    if (lowerAns.contains('achiev') || lowerAns.contains('proud')) {
      return AdaptiveAssessmentStep.question(
        pickUnique(const [
          AdaptiveQuestion(
            question: 'What made you feel proud?',
            answerType: AssessmentAnswerType.textInput,
            options: [],
            category: 'achievement_detail',
            nextQuestionContext: 'Explore achievement details',
            allowVoice: true,
            isFallback: true,
          ),
          AdaptiveQuestion(
            question: 'How important was it to you?',
            answerType: AssessmentAnswerType.intensitySlider,
            options: ['1', '10'],
            category: 'achievement_importance',
            nextQuestionContext: 'Measure personal significance',
            isFallback: true,
          ),
        ]),
      );
    }

    if (lowerAns.contains('stud') || lowerAns.contains('exam') || lowerAns.contains('work')) {
      return AdaptiveAssessmentStep.question(
        pickUnique(const [
          AdaptiveQuestion(
            question: 'Is it workload or expectations?',
            answerType: AssessmentAnswerType.visualCards,
            options: [
              'Heavy workload',
              'Exams or deadlines',
              'Expectations',
              'Lack of rest',
              'Something else',
            ],
            category: 'academic_pressure',
            nextQuestionContext: 'Clarify study or work stressor',
            isFallback: true,
          ),
          AdaptiveQuestion(
            question: 'How intense is this feeling?',
            answerType: AssessmentAnswerType.intensitySlider,
            options: ['1', '10'],
            category: 'stress_intensity',
            nextQuestionContext: 'Gauge intensity of academic/work stress',
            isFallback: true,
          ),
        ]),
      );
    }

    if (lowerAns.contains('future')) {
      return AdaptiveAssessmentStep.question(
        pickUnique(const [
          AdaptiveQuestion(
            question: 'What part of the future feels uncertain?',
            answerType: AssessmentAnswerType.visualCards,
            options: [
              'Career or studies',
              'Personal goals',
              'Relationships',
              'Everything',
            ],
            category: 'future_uncertainty',
            nextQuestionContext: 'Narrow down future uncertainty',
            isFallback: true,
          ),
          AdaptiveQuestion(
            question: 'Want to focus on one small step?',
            answerType: AssessmentAnswerType.yesNoNotSure,
            options: ['Yes', 'No', 'Not sure'],
            category: 'grounding_step',
            nextQuestionContext: 'Offer gentle grounding choice',
            isFallback: true,
          ),
        ]),
      );
    }

    if (lowerAns.contains('mental') || lowerAns.contains('both')) {
      return AdaptiveAssessmentStep.question(
        pickUnique(const [
          AdaptiveQuestion(
            question: 'Got a lot on your mind today?',
            answerType: AssessmentAnswerType.yesNoNotSure,
            options: ['Yes', 'No', 'Not sure'],
            category: 'mental_load',
            nextQuestionContext: 'Check mental load behind tiredness',
            isFallback: true,
          ),
          AdaptiveQuestion(
            question: 'What kind of rest sounds good?',
            answerType: AssessmentAnswerType.activityIllustration,
            options: [
              'A short screen break',
              'Quiet breathing',
              'Early sleep tonight',
              'Light music or stillness',
            ],
            category: 'rest_preference',
            nextQuestionContext: 'Identify preferred recovery step',
            isFallback: true,
          ),
        ]),
      );
    }

    if (lowerAns.contains('physical')) {
      return AdaptiveAssessmentStep.question(
        pickUnique(const [
          AdaptiveQuestion(
            question: 'Was today physically busy?',
            answerType: AssessmentAnswerType.yesNoNotSure,
            options: ['Yes', 'No', 'Not sure'],
            category: 'physical_load',
            nextQuestionContext: 'Check physical activity load',
            isFallback: true,
          ),
          AdaptiveQuestion(
            question: 'How drained does your body feel?',
            answerType: AssessmentAnswerType.intensitySlider,
            options: ['1', '10'],
            category: 'fatigue_intensity',
            nextQuestionContext: 'Rate physical fatigue intensity',
            isFallback: true,
          ),
        ]),
      );
    }

    if (lowerAns.contains('missing')) {
      return AdaptiveAssessmentStep.question(
        pickUnique(const [
          AdaptiveQuestion(
            question: 'Want to talk about who you miss?',
            answerType: AssessmentAnswerType.voice,
            options: [],
            category: 'missing_reflection',
            nextQuestionContext: 'Invite optional reflection on missing someone',
            allowVoice: true,
            isFallback: true,
          ),
          AdaptiveQuestion(
            question: 'Would talking to someone help?',
            answerType: AssessmentAnswerType.yesNoNotSure,
            options: ['Yes', 'No', 'Not sure'],
            category: 'support_check',
            nextQuestionContext: 'Explore safe support option',
            isFallback: true,
          ),
        ]),
      );
    }

    // General follow-up progression — varied interaction types
    return AdaptiveAssessmentStep.question(
      pickUnique(const [
        AdaptiveQuestion(
          question: 'How intense is this feeling?',
          answerType: AssessmentAnswerType.intensitySlider,
          options: ['1', '10'],
          category: 'overall_intensity',
          nextQuestionContext: 'Measure emotional intensity',
          isFallback: true,
        ),
        AdaptiveQuestion(
          question: 'How long have you felt this way?',
          answerType: AssessmentAnswerType.timeline,
          options: [
            'Just now',
            'Since morning',
            'Afternoon',
            'All day',
          ],
          category: 'mood_timeline',
          nextQuestionContext: 'Anchor mood across the day',
          isFallback: true,
        ),
        AdaptiveQuestion(
          question: 'Tap the feeling closest to you.',
          answerType: AssessmentAnswerType.emotion3d,
          options: [
            'Peace',
            'Worry',
            'Hope',
            'Heavy',
            'Light',
          ],
          category: 'interactive_3d_nuance',
          nextQuestionContext: 'Explore 3D emotional nuance',
          isFallback: true,
        ),
        AdaptiveQuestion(
          question: 'Which emoji fits right now?',
          answerType: AssessmentAnswerType.emoji,
          options: [
            '😊 Grateful',
            '😌 Peaceful',
            '😟 Worried',
            '😴 Drained',
            '😕 Unsure',
          ],
          category: 'nuanced_emotions',
          nextQuestionContext: 'Capture nuanced or mixed feelings',
          isFallback: true,
        ),
      ]),
    );
  }

  AssessmentReflection _buildFallbackReflection({
    required String initialMood,
    required List<AssessmentTurn> history,
  }) {
    final lowerAll =
        history.map((h) => h.answer.toLowerCase()).join(' | ');
    final experiences = _extractExperiences(history);
    final identified = <String>[initialMood];

    String? secondary;
    if (lowerAll.contains('worr') || lowerAll.contains('exam') || lowerAll.contains('future')) {
      secondary = 'Worried';
    } else if (lowerAll.contains('achiev') || lowerAll.contains('proud')) {
      secondary = 'Proud';
    } else if (lowerAll.contains('mental') || lowerAll.contains('drained')) {
      secondary = 'Mentally Fatigued';
    } else if (lowerAll.contains('friend') || lowerAll.contains('family')) {
      secondary = 'Connected';
    }
    if (secondary != null && !identified.contains(secondary)) {
      identified.add(secondary);
    }

    String actId = 'calm-flow';
    String actTitle = 'Calm Flow';
    final lowerMood = initialMood.toLowerCase();
    if (lowerMood == 'tired' || lowerAll.contains('mental') || lowerAll.contains('rest')) {
      actId = 'focus-meditation';
      actTitle = 'Focus & Meditation';
    } else if (lowerMood == 'anxious' || lowerAll.contains('worr') || lowerAll.contains('pressure')) {
      actId = 'mindful-bubble-pop';
      actTitle = 'Mindful Bubble Pop';
    } else if (lowerMood == 'sad' || lowerMood == 'confused') {
      actId = 'reflective-journaling';
      actTitle = 'Reflective Journaling';
    } else if (lowerMood == 'happy' || lowerMood == 'calm' || lowerMood == 'excited') {
      actId = 'cloud-drawing';
      actTitle = 'Cloud Drawing';
    }

    final stress = _estimateStress(initialMood, history);
    final expSummary = experiences.isNotEmpty
        ? 'You shared details around ${experiences.take(2).join(" and ")}.'
        : 'You paused to check in with your current emotional state.';

    return AssessmentReflection(
      initialMood: initialMood,
      primaryMood: initialMood,
      secondaryMood: secondary,
      identifiedEmotions: identified,
      mainExperiences: experiences,
      emotionalSummary:
          'You started by reporting "$initialMood"${secondary != null ? ' with signs of feeling $secondary' : ''}. $expSummary',
      mindyReflection: secondary == 'Worried'
          ? 'Thank you for sharing honestly, even when mixed feelings show up. Taking things one small step at a time is more than enough today.'
          : 'Thank you for taking a quiet moment to check in with yourself. Noticing how your day shaped your mood is a meaningful act of self-care.',
      observations: [
        'User-reported initial mood: $initialMood',
        if (secondary != null) 'AI-inferred theme from answers: $secondary',
      ],
      suggestions: [
        'Try $actTitle for a few unhurried minutes if it feels helpful right now.',
      ],
      recommendedActivityId: actId,
      recommendedActivityTitle: actTitle,
      suggestedStressLevel: stress,
      isFallback: true,
    );
  }

  List<String> _extractExperiences(List<AssessmentTurn> history) {
    return history
        .where((t) =>
            !t.skipped &&
            t.answer.trim().isNotEmpty &&
            t.answer != 'Prefer not to say' &&
            t.answer != 'Not sure')
        .map((t) => t.answer.trim())
        .toList();
  }

  int _estimateStress(String initialMood, List<AssessmentTurn> history) {
    for (final t in history.reversed) {
      if (t.answerType == AssessmentAnswerType.intensitySlider) {
        final parsed = int.tryParse(t.answer.replaceAll(RegExp(r'[^0-9]'), ''));
        if (parsed != null) return parsed.clamp(1, 10);
      }
    }
    switch (initialMood.toLowerCase()) {
      case 'anxious':
      case 'angry':
        return 7;
      case 'sad':
      case 'tired':
      case 'confused':
        return 6;
      case 'calm':
      case 'happy':
      case 'excited':
        return 3;
      default:
        return 5;
    }
  }
}
