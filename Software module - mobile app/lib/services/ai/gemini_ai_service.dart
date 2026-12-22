import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../features/mindy_chat/domain/chat_message_model.dart';
import '../api/api_client.dart';
import 'mindy_ai_rules.dart';

class MindyAiResponse {
  final String reply;
  final String? suggestedActivityId;
  final String? suggestedActivityTitle;
  final bool isCrisisAlert;
  final String provider;
  final String? failureCategory;

  const MindyAiResponse({
    required this.reply,
    this.suggestedActivityId,
    this.suggestedActivityTitle,
    this.isCrisisAlert = false,
    this.provider = 'offline-fallback',
    this.failureCategory,
  });
}

class GeminiAiService {
  final http.Client _client;
  final ApiClient _apiClient;

  GeminiAiService({http.Client? client, ApiClient? apiClient})
      : _client = client ?? http.Client(),
        _apiClient = apiClient ?? ApiClient();

  Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(AppConstants.keyGeminiApiKey);
    if (stored != null && stored.trim().isNotEmpty) {
      return stored.trim();
    }
    const envKey = String.fromEnvironment('GEMINI_API_KEY');
    return envKey.isNotEmpty ? envKey : null;
  }

  Future<void> setApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyGeminiApiKey, key);
  }

  static String mapLanguageCode(String language) {
    final lower = language.toLowerCase();
    if (lower.contains('tanglish')) return 'tanglish';
    if (lower.contains('tamil')) return 'ta';
    return 'en';
  }

  /// Detects English, Tamil (Unicode script), or Tanglish from the user's
  /// latest message while preserving [currentLanguage] on ambiguous follow-ups.
  static String detectLanguage(String message, String currentLanguage) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return currentLanguage;

    // Tamil Unicode block: U+0B80..U+0BFF
    if (RegExp(r'[\u0B80-\u0BFF]').hasMatch(trimmed)) {
      return 'Tamil';
    }

    final lower = trimmed.toLowerCase();
    if (RegExp(r'\b(speak|reply|talk|chat)\s+in\s+english\b').hasMatch(lower)) {
      return 'English';
    }
    if (RegExp(r'\b(speak|reply|talk|chat)\s+in\s+tamil\b').hasMatch(lower)) {
      return 'Tamil';
    }
    if (RegExp(r'\b(speak|reply|talk|chat)\s+in\s+tanglish\b').hasMatch(lower)) {
      return 'Tanglish';
    }

    const tanglishLexicon = <String>{
      'inniku',
      'innaiku',
      'konjam',
      'irukken',
      'iruken',
      'iruku',
      'irukku',
      'irukka',
      'eppadi',
      'epdi',
      'enna',
      'romba',
      'nalla',
      'illai',
      'illa',
      'panna',
      'pannunga',
      'sollu',
      'sollunga',
      'theriyala',
      'theriyum',
      'bayam',
      'bayama',
      'kavalai',
      'kashtam',
      'kashtama',
      'manasu',
      'mudiyala',
      'vanakkam',
      'nanri',
      'nandri',
      'ungalukku',
      'enakku',
      'enaku',
      'unaku',
      'unakku',
      'inga',
      'anga',
      'ippo',
      'appo',
      'aana',
      'athu',
      'ithu',
      'vera',
      'seri',
      'sari',
      'vaanga',
      'ponga',
      'parunga',
      'kandippa',
      'pothum',
      'vendam',
      'venum',
      'edhuku',
      'edho',
      'appadi',
      'ipdi',
      'thookam',
      'thalaivali',
    };

    final words = RegExp(r'[a-z]+')
        .allMatches(lower)
        .map((m) => m.group(0)!)
        .toList();
    int tanglishHits = 0;
    for (final w in words) {
      if (tanglishLexicon.contains(w)) {
        tanglishHits++;
      }
    }
    if (tanglishHits >= 1) {
      return 'Tanglish';
    }

    return currentLanguage;
  }

  Future<String> generateMindyResponse({
    required String userMessage,
    required String language,
    String? userName,
    List<ChatMessage> history = const [],
    Map<String, dynamic>? recentVitals,
  }) async {
    final detailed = await generateDetailedMindyResponse(
      userMessage: userMessage,
      language: language,
      userName: userName,
      history: history,
      recentVitals: recentVitals,
    );
    return detailed.reply;
  }

  Future<MindyAiResponse> generateDetailedMindyResponse({
    required String userMessage,
    required String language,
    String? userName,
    List<ChatMessage> history = const [],
    Map<String, dynamic>? recentVitals,
  }) async {
    // 1. Immediate safety check before any network dependency
    if (MindyAiRules.isCrisisQuery(userMessage)) {
      return MindyAiResponse(
        reply: _generateCrisisResponse(language),
        isCrisisAlert: true,
        provider: 'safety-protocol',
      );
    }

    // 2. Primary route: FastAPI /api/chat companion endpoint (matching backend/main.py)
    final apiKey = await getApiKey();
    final hasDirectKey = apiKey != null && apiKey.trim().isNotEmpty;
    debugPrint(
      '[MindyAI] apiKeyConfigured=$hasDirectKey selectedModel=${AppConstants.geminiModel} language=$language',
    );
    final backendReply = await _tryFastApiChat(
      userMessage: userMessage,
      language: language,
      userName: userName,
      history: history,
      recentVitals: recentVitals,
      timeout: hasDirectKey
          ? const Duration(seconds: 3)
          : const Duration(seconds: 15),
    );
    if (backendReply != null) {
      return backendReply;
    }

    // 3. Secondary route: Direct Gemini REST API when a valid API key is configured
    if (hasDirectKey) {
      return await _tryDirectGemini(
        apiKey: apiKey.trim(),
        userMessage: userMessage,
        language: language,
        userName: userName,
        history: history,
        recentVitals: recentVitals,
      );
    }

    // 4. Empathetic multilingual intelligent offline fallback engine (no API key / backend)
    final failureCategory = ApiClient.hasConfiguredProductionBackend
        ? 'backend_unreachable'
        : 'missing_key';
    debugPrint(
      '[MindyAI] apiKeyConfigured=false failureCategory=$failureCategory fallback=offline-fallback',
    );
    await Future.delayed(const Duration(milliseconds: 650));
    final suggestedId = recentVitals?['suggestedActivityId']?.toString() ??
        _pickSuggestedActivityId(userMessage, recentVitals);
    final suggestedTitle =
        recentVitals?['suggestedActivityTitle']?.toString() ??
            _titleForActivityId(suggestedId);
    return MindyAiResponse(
      reply: _generateContextualResponse(
        userMessage,
        language,
        userName,
        recentVitals: recentVitals,
      ),
      suggestedActivityId: suggestedId,
      suggestedActivityTitle: suggestedTitle,
      provider: 'offline-fallback',
      failureCategory: failureCategory,
    );
  }

  String? _pickSuggestedActivityId(
    String query,
    Map<String, dynamic>? recentVitals,
  ) {
    final lower = query.toLowerCase();
    final stressVal = (recentVitals?['stressLevel'] as num?)?.toDouble() ??
        (recentVitals?['averageStress7d'] as num?)?.toDouble();
    if (lower.contains('breath') ||
        lower.contains('calm') ||
        lower.contains('stress') ||
        lower.contains('anxious') ||
        (stressVal != null && stressVal >= 6.0)) {
      return 'calm-flow';
    }
    if (lower.contains('focus') || lower.contains('distract')) {
      return 'focus-switch';
    }
    if (lower.contains('memory') || lower.contains('game')) {
      return 'memory-matrix';
    }
    if (lower.contains('logic') || lower.contains('puzzle')) {
      return 'logic-escape';
    }
    return null;
  }

  String? _titleForActivityId(String? id) {
    switch (id) {
      case 'calm-flow':
        return 'Calm Flow';
      case 'focus-switch':
        return 'Focus Switch';
      case 'memory-matrix':
        return 'Memory Matrix';
      case 'pattern-architect':
        return 'Pattern Architect';
      case 'logic-escape':
        return 'Logic Escape';
      case 'focus-meditation':
        return 'Focus & Meditation';
      case 'reflective-journaling':
        return 'Reflective Journaling';
      case 'constructive-reframe':
        return 'Constructive Reframe';
      case 'mindful-bubble-pop':
        return 'Mindful Bubble Pop';
      case 'cloud-drawing':
        return 'Cloud Drawing';
      case 'gentle-focus':
        return 'Gentle Focus Game';
      default:
        return null;
    }
  }

  Future<MindyAiResponse> _tryDirectGemini({
    required String apiKey,
    required String userMessage,
    required String language,
    String? userName,
    List<ChatMessage> history = const [],
    Map<String, dynamic>? recentVitals,
  }) async {
    final cleanPrompt = userMessage.trim();
    final trimmedHistory = history
        .where((m) =>
            m.id != 'welcome_1' &&
            m.provider != 'connection-error' &&
            m.text.trim().isNotEmpty)
        .toList();
    final recentSlice = trimmedHistory.length > 10
        ? trimmedHistory.sublist(trimmedHistory.length - 10)
        : trimmedHistory;

    final contents = recentSlice
        .map((m) => {
              'role': m.isUser ? 'user' : 'model',
              'parts': [
                {'text': m.text.trim()}
              ],
            })
        .toList();

    if (contents.isEmpty ||
        contents.last['role'] != 'user' ||
        ((contents.last['parts'] as List).first as Map)['text'] !=
            cleanPrompt) {
      contents.add({
        'role': 'user',
        'parts': [
          {'text': cleanPrompt}
        ],
      });
    }

    final languageInstruction = switch (language.toLowerCase()) {
      'tamil' =>
        'Respond naturally in Tamil using Tamil Unicode script (தமிழ்). Do NOT translate or switch to English unless the user explicitly asks.',
      'tanglish' =>
        'Respond naturally in conversational Tanglish (Tamil words written using English letters, warm and supportive).',
      _ => 'Respond naturally in warm, empathetic English.',
    };

    final systemText = '''
${MindyAiRules.systemPrompt}

User Name: ${(userName != null && userName.trim().isNotEmpty) ? userName.trim() : 'Friend'}
Current Language: $language
Language Rule: $languageInstruction Preserve this language across follow-up messages unless the user switches.
${recentVitals != null && recentVitals.isNotEmpty ? 'User Wellness & Check-in Context (only permitted self-reports & consented notes): $recentVitals' : ''}
''';

    String lastFailureCategory = 'network';

    for (final model in AppConstants.geminiFallbackModels) {
      final sw = Stopwatch()..start();
      debugPrint(
        '[MindyAI] requestStarted=true apiKeyConfigured=true selectedModel=$model',
      );
      try {
        final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
        );
        final payloadBytes = utf8.encode(jsonEncode({
          'systemInstruction': {
            'parts': [
              {'text': systemText}
            ],
          },
          'contents': contents,
          'generationConfig': {
            'temperature': 0.7,
            'maxOutputTokens': 2048,
          },
        }));

        final response = await _client
            .post(
              url,
              headers: {'Content-Type': 'application/json; charset=utf-8'},
              body: payloadBytes,
            )
            .timeout(const Duration(seconds: 22));

        sw.stop();
        debugPrint(
          '[MindyAI] selectedModel=$model httpStatusCode=${response.statusCode} durationMs=${sw.elapsedMilliseconds}',
        );

        if (response.statusCode == 200) {
          try {
            final decodedBody =
                utf8.decode(response.bodyBytes, allowMalformed: true);
            final data = jsonDecode(decodedBody);
            final parts = data['candidates']?[0]?['content']?['parts'] as List?;
            final text = parts
                ?.map((p) => p is Map ? (p['text']?.toString() ?? '') : '')
                .join()
                .trim();
            if (text != null && text.isNotEmpty) {
              debugPrint(
                '[MindyAI] selectedModel=$model responseParsed=true durationMs=${sw.elapsedMilliseconds}',
              );
              return MindyAiResponse(
                reply: text,
                provider: 'gemini-direct',
              );
            }
            lastFailureCategory = 'empty_response';
            debugPrint(
              '[MindyAI] selectedModel=$model responseParsed=false failureCategory=empty_response durationMs=${sw.elapsedMilliseconds}',
            );
          } catch (_) {
            lastFailureCategory = 'parse_error';
            debugPrint(
              '[MindyAI] selectedModel=$model responseParsed=false failureCategory=parse_error durationMs=${sw.elapsedMilliseconds}',
            );
          }
        } else if (response.statusCode == 401 || response.statusCode == 403) {
          lastFailureCategory = 'auth';
          debugPrint(
            '[MindyAI] selectedModel=$model responseParsed=false failureCategory=auth durationMs=${sw.elapsedMilliseconds}',
          );
          break;
        } else if (response.statusCode == 429) {
          lastFailureCategory = 'quota';
          debugPrint(
            '[MindyAI] selectedModel=$model responseParsed=false failureCategory=quota durationMs=${sw.elapsedMilliseconds}',
          );
          break;
        } else if (response.statusCode == 404) {
          lastFailureCategory = 'model_not_found';
          debugPrint(
            '[MindyAI] selectedModel=$model responseParsed=false failureCategory=model_not_found durationMs=${sw.elapsedMilliseconds}',
          );
        } else {
          lastFailureCategory = 'server_error';
          debugPrint(
            '[MindyAI] selectedModel=$model responseParsed=false failureCategory=server_error durationMs=${sw.elapsedMilliseconds}',
          );
        }
      } on TimeoutException {
        sw.stop();
        lastFailureCategory = 'timeout';
        debugPrint(
          '[MindyAI] selectedModel=$model responseParsed=false failureCategory=timeout durationMs=${sw.elapsedMilliseconds}',
        );
      } catch (_) {
        sw.stop();
        lastFailureCategory = 'network';
        debugPrint(
          '[MindyAI] selectedModel=$model responseParsed=false failureCategory=network durationMs=${sw.elapsedMilliseconds}',
        );
      }
    }

    return MindyAiResponse(
      reply: _connectionErrorReply(language, lastFailureCategory),
      provider: 'connection-error',
      failureCategory: lastFailureCategory,
    );
  }

  String _connectionErrorReply(String language, String failureCategory) {
    final code = mapLanguageCode(language);
    if (code == 'ta') {
      return switch (failureCategory) {
        'auth' =>
          'Gemini API திறவுகோல் (API key) அங்கீகரிக்கப்படவில்லை. Profile Settings-ல் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.',
        'quota' =>
          'Gemini API பயன்பாட்டு வரம்பு தற்காலிகமாக நிறைவடைந்துள்ளது. சிறிது நேரம் கழித்து மீண்டும் முயற்சிக்கவும்.',
        _ =>
          'Live Mindy AI-உடன் இப்போது இணைக்க முடியவில்லை ($failureCategory). இணைய இணைப்பைச் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.',
      };
    }
    if (code == 'tanglish') {
      return switch (failureCategory) {
        'auth' =>
          'Gemini API key authenticate aagala. Profile Settings-la check pannitu thirumba try pannunga.',
        'quota' =>
          'Gemini API rate limit reach aayiduchi. Konjam neram kazhichu thirumba try pannunga.',
        _ =>
          'Live Mindy AI kooda ippo connect aaga mudiyala ($failureCategory). Internet check pannitu Retry press pannunga.',
      };
    }
    return switch (failureCategory) {
      'auth' =>
        'Gemini API authentication failed. Please verify your API key in Profile Settings and retry.',
      'quota' =>
        'Gemini API rate limit was reached. Please wait a moment and tap Retry.',
      _ =>
        'Could not reach Live Mindy AI right now ($failureCategory). Please check your connection and tap Retry.',
    };
  }

  Future<MindyAiResponse?> _tryFastApiChat({
    required String userMessage,
    required String language,
    String? userName,
    List<ChatMessage> history = const [],
    Map<String, dynamic>? recentVitals,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final cleanPrompt = userMessage.trim();
      final trimmedHistory = history
          .where((m) => m.id != 'welcome_1' && m.text.trim().isNotEmpty)
          .toList();
      final recentSlice = trimmedHistory.length > 10
          ? trimmedHistory.sublist(trimmedHistory.length - 10)
          : trimmedHistory;

      final messagesPayload = recentSlice
          .map((m) => {
                'role': m.isUser ? 'user' : 'assistant',
                'content': m.text.trim(),
              })
          .toList();

      if (messagesPayload.isEmpty ||
          messagesPayload.last['role'] != 'user' ||
          messagesPayload.last['content'] != cleanPrompt) {
        messagesPayload.add({'role': 'user', 'content': cleanPrompt});
      }

      final body = <String, dynamic>{
        'messages': messagesPayload,
        'user_name': (userName != null && userName.trim().isNotEmpty)
            ? userName.trim()
            : 'Friend',
        'age_mode': 'adult',
        'language': mapLanguageCode(language),
        'language_label': language,
      };

      if (recentVitals != null && recentVitals.isNotEmpty) {
        if (recentVitals['mood'] != null) {
          body['recent_mood'] = recentVitals['mood'];
        }
        if (recentVitals['stressLevel'] != null) {
          body['recent_stress'] = recentVitals['stressLevel'];
        }
        if (recentVitals['activitiesCount'] != null) {
          body['activities_count'] = recentVitals['activitiesCount'];
        }
        if (recentVitals['recentActivity'] != null) {
          body['recent_activity'] = recentVitals['recentActivity'];
        }
        if (recentVitals['twinWellbeing'] != null) {
          body['wellbeing_score'] = recentVitals['twinWellbeing'];
        }
        if (recentVitals['gardenXP'] != null) {
          body['garden_xp'] = recentVitals['gardenXP'];
        }
        if (recentVitals['dominantMood'] != null) {
          body['dominant_mood_7d'] = recentVitals['dominantMood'];
        }
        if (recentVitals['averageStress7d'] != null) {
          body['average_stress_7d'] = recentVitals['averageStress7d'];
        }
        if (recentVitals['checkInsLast7Days'] != null) {
          body['checkins_7d'] = recentVitals['checkInsLast7Days'];
        }
        if (recentVitals['consistencyDaysLast7'] != null) {
          body['consistency_days_7d'] = recentVitals['consistencyDaysLast7'];
        }
        if (recentVitals['analysisObservation'] != null) {
          body['analysis_observation'] = recentVitals['analysisObservation'];
        }
        if (recentVitals['consentedReflections'] != null) {
          body['consented_reflections'] = recentVitals['consentedReflections'];
        }
      }

      final res = await _apiClient.post(
        AppConstants.endpointChat,
        body,
        timeout: timeout,
      );

      final reply = res['reply']?.toString().trim();
      if (reply == null || reply.isEmpty) return null;

      final suggested = res['suggested_activity'];
      String? actId;
      String? actTitle;
      if (suggested is Map<String, dynamic>) {
        actId = suggested['id']?.toString();
        actTitle = suggested['title']?.toString();
      }

      return MindyAiResponse(
        reply: reply,
        suggestedActivityId: actId,
        suggestedActivityTitle: actTitle,
        isCrisisAlert: res['crisis_support'] == true,
        provider: 'fastapi-${res['provider']?.toString() ?? 'companion'}',
      );
    } on ApiFailure catch (e) {
      if (ApiClient.hasConfiguredProductionBackend &&
          (e.statusCode == 401 ||
              e.statusCode == 403 ||
              e.statusCode == 429 ||
              (e.statusCode != null && e.statusCode! >= 500))) {
        final category = switch (e.statusCode) {
          401 || 403 => 'auth',
          429 => 'quota',
          _ => 'server_error',
        };
        debugPrint(
          '[MindyAI] backendHttpStatus=${e.statusCode} failureCategory=$category',
        );
        return MindyAiResponse(
          reply: _connectionErrorReply(language, category),
          provider: 'connection-error',
          failureCategory: category,
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  String _generateCrisisResponse(String language) {
    if (language.toLowerCase().contains('tamil') && !language.toLowerCase().contains('tanglish')) {
      return 'நீங்கள் மிகவும் கடினமான சூழலில் இருப்பதை நான் உணர்கிறேன். '
          'தயவுசெய்து உங்கள் நல்வாழ்வு மிகவும் முக்கியமானது என்பதை நினைவில் வையுங்கள். '
          'இப்போதே இந்த இலவச உதவி எண்களைத் தொடர்பு கொள்ளுங்கள்:\n'
          '• Tele-MANAS (மனநல உதவி): 14416 அல்லது 1800-891-4416\n'
          '• Vandrevala Foundation: +91 9999 666 555\n'
          '• அவசர உதவி: 112\n\n'
          'நீங்கள் தனியாக இல்லை, உங்களுக்கு உதவ தொழில்முறை ஆலோசகர்கள் தயாராக உள்ளனர்.';
    } else if (language.toLowerCase().contains('tanglish')) {
      return 'Neenga romba difficult situation la irukinga nu puriyudhu. '
          'Unga life romba precious. Please immediate help kaga indha helplines contact pannunga:\n'
          '• Tele-MANAS Mental Health Helpline: 14416 or 1800-891-4416\n'
          '• Vandrevala Foundation: +91 9999 666 555\n'
          '• Emergency: 112\n\n'
          'Neenga thaniya illa, ungalukku help panna counsellors eppovum ready ah irukkanga.';
    }

    return 'I hear how deeply overwhelmed and exhausted you are feeling right now. '
        'Please know that your life and well-being are profoundly valuable, and you do not have to carry this alone. '
        'Please connect immediately with dedicated support:\n\n'
        '• Tele-MANAS (24/7 Free Helpline): 14416 or 1800-891-4416\n'
        '• Vandrevala Foundation: +91 9999 666 555\n'
        '• Emergency Services: 112 (India) / 988 (USA)\n\n'
        'Please consider reaching out to a loved one or professional right now.';
  }

  String _generateContextualResponse(
    String query,
    String language,
    String? userName, {
    Map<String, dynamic>? recentVitals,
  }) {
    final lower = query.toLowerCase();
    final isTamil = language.toLowerCase().contains('tamil') &&
        !language.toLowerCase().contains('tanglish');
    final isTanglish = language.toLowerCase().contains('tanglish');

    final recentMood = recentVitals?['mood']?.toString() ??
        recentVitals?['dominantMood']?.toString();
    final stressVal =
        recentVitals?['stressLevel'] ?? recentVitals?['averageStress7d'];
    final actCount = (recentVitals?['activitiesCount'] as num?)?.toInt();
    final recentActivity = recentVitals?['recentActivity']?.toString();
    final gardenXP = (recentVitals?['gardenXP'] as num?)?.toInt();
    final gardenPlants = (recentVitals?['gardenPlants'] as num?)?.toInt();
    final twinWellbeing = (recentVitals?['twinWellbeing'] as num?)?.toInt();
    final checkIns7d = (recentVitals?['checkInsLast7Days'] as num?)?.toInt();
    final consistency7d =
        (recentVitals?['consistencyDaysLast7'] as num?)?.toInt();
    final observation = recentVitals?['analysisObservation']?.toString();
    final consentedNotes = (recentVitals?['consentedReflections'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];

    // 1. Stress / Anxiety prompts
    if (lower.contains('stress') || lower.contains('anxious') || lower.contains('tense') || lower.contains('bayama')) {
      if (isTamil) {
        return 'மனஅழுத்தம் அல்லது பதட்டம் ஏற்படும் போது நமது உடல் வேகமாக இயங்கத் தொடங்கும். '
            'இப்போது என்னுடன் ஒரு எளிய மூச்சுப் பயிற்சியை முயற்சி செய்யுங்கள்: 4 வினாடிகள் ஆழமாக மூச்சை உள்ளிழுத்து, 4 வினாடிகள் பிடித்து வைத்து, பின்னர் 4 வினாடிகள் மெதுவாக வெளியே விடுங்கள். '
            'உங்கள் மனதை அமைதிப்படுத்த இது உதவும்.';
      } else if (isTanglish) {
        return 'Stress or tension varappo namma body romba hyper-alert aagidum. '
            'Ippo enkooda oru simple box-breathing exercise try pannalama? 4 seconds deep ah inhale pannunga, 4 seconds hold pannunga, and 4 seconds slow ah exhale pannunga. '
            'Unga mind calm aaga idhu romba help pannum.';
      }
      return 'I hear you. When stress rises, our nervous system enters high alert. '
          'Let\'s take a mindful pause together right now. '
          'Try this simple 4-4-4 Box Breathing:\n'
          '1. Inhale gently through your nose for 4 counts\n'
          '2. Hold your breath calmly for 4 counts\n'
          '3. Exhale softly through your mouth for 4 counts\n\n'
          'Notice your shoulders dropping and tension melting away. Would you like to do another round?';
    }

    // 2. Breathing exercise prompts
    if (lower.contains('breath') || lower.contains('relax') || lower.contains('relax panna')) {
      if (isTamil) {
        return 'நிதானமாக அமருங்கள். உங்கள் கண்களை மெதுவாக மூடி, உங்கள் கவனத்தை மூச்சின் மீது செலுத்துங்கள். '
            'ஆழமாக உள்ளிழுக்கவும்... மெதுவாக வெளியிடவும். நீங்கள் பாதுகாப்பாகவும் அமைதியாகவும் இருக்கிறீர்கள் என்பதை உணருங்கள்.';
      } else if (isTanglish) {
        return 'Comfortable ah ukkarunga. Kannai smooth ah close pannitu, unga breath mela focus pannunga. '
            'Deep ah breathe in pannunga... slow ah release pannunga. Mind relax aagardhai feel pannunga.';
      }
      return 'Here is a grounding 4-7-8 relaxation practice:\n'
          '• Inhale deeply through your nose for 4 seconds.\n'
          '• Hold that breath gently for 7 seconds.\n'
          '• Exhale completely through your mouth with a soft sound for 8 seconds.\n\n'
          'Repeating this three times helps signal to your autonomic system that it is safe to rest.';
    }

    // 3. Wellness summary prompt
    if (lower.contains('wellness') || lower.contains('week') || lower.contains('report') || lower.contains('progress')) {
      final hasUserSummary = recentMood != null || actCount != null;
      if (isTamil) {
        if (hasUserSummary) {
          return 'உங்கள் சமீபத்திய பதிவுகளின்படி (${recentMood ?? "சமநிலை"}, செயல்பாடுகள்: ${actCount ?? 0}${twinWellbeing != null ? ", நலன்: $twinWellbeing/100" : ""}), உங்கள் மனநலப் பயணம் சீராகத் தொடர்கிறது. சிறிய மூச்சுப்பயிற்சிகள் மேலும் அமைதி தரும்.';
        }
        return 'நீங்கள் ஆஃப்லைன் உரையாடல் பயன்முறையில் உள்ளீர்கள். இன்றைய மனநிலை பதிவைச் சேர்த்தால், உங்கள் தனிப்பட்ட நலன் குறித்த சுருக்கத்தைக் காணலாம்.';
      } else if (isTanglish) {
        if (hasUserSummary) {
          return 'Unga recent check-in (${recentMood ?? "balanced"}${stressVal != null ? ", stress $stressVal/10" : ""}) and ${actCount ?? 0} completed practices${gardenPlants != null && gardenPlants > 0 ? " + $gardenPlants Garden plants" : ""} partha, nalla steady rhythm maintain panreenga!';
        }
        return 'Ippo offline fallback mode-la irukkom. Mood check-in log pannina unga recent wellness summary inga clear-aa theriyum.';
      }
      if (hasUserSummary) {
        final extras = <String>[
          if (consistency7d != null && checkIns7d != null)
            '$checkIns7d check-ins across $consistency7d/7 days',
          if (recentActivity != null) 'latest practice: $recentActivity',
          if (gardenXP != null && gardenXP > 0) 'Sanctuary: $gardenXP XP',
          if (twinWellbeing != null) 'Twin wellbeing: $twinWellbeing/100',
        ];
        final extraLine = extras.isNotEmpty ? ' (${extras.join(', ')})' : '';
        final obsLine =
            observation != null ? '\n\nPattern note: $observation' : '';
        final noteLine = consentedNotes.isNotEmpty
            ? '\nIn your recent reflection you shared: "${consentedNotes.first}".'
            : '';
        return 'Based on your self-reported check-ins (${recentMood ?? "no mood logged yet"}${stressVal != null ? ', stress $stressVal/10' : ''}) and ${actCount ?? 0} completed practices$extraLine, here is a simple reflection:$obsLine$noteLine\n\nWould you like to try Calm Flow breathing or unpack what felt heaviest or most supportive recently?';
      }
      return 'I am currently replying in offline companion mode. Log a mood or video check-in or complete a wellness practice so I can reflect on your real patterns. What feels most present for you right now?';
    }

    // 4. Mini-games & 3D Digital Garden Sanctuary prompts
    if (lower.contains('game') || lower.contains('garden') || lower.contains('plant') || lower.contains('play')) {
      if (isTamil) {
        return 'உங்கள் 3D டிஜிட்டல் தோட்டத்தில் தற்போது ${gardenPlants ?? 0} செடிகள் (${gardenXP ?? 0} XP) உள்ளன. Memory Matrix, Focus Switch அல்லது Calm Flow பயிற்சிகள் மன அமைதியை அதிகரிக்கும்.';
      } else if (isTanglish) {
        return 'Unga 3D Digital Garden-la ${gardenPlants ?? 0} plants (${gardenXP ?? 0} XP) growth-oda irukku. Memory Matrix, Focus Switch illa Calm Flow try pannunga — daily pace smooth-aa irukkum!';
      }
      return 'Your 3D Digital Garden currently nurtures ${gardenPlants ?? 0} living plant${gardenPlants == 1 ? '' : 's'} (${gardenXP ?? 0} XP). '
          'For calm engagement without pressure, try Memory Matrix, Pattern Architect, Focus Switch, Logic Escape, or Calm Flow in Activities — what sounds most refreshing right now?';
    }

    // Default conversational response (gently weaves permitted check-in context when relevant)
    if (isTamil) {
      return 'நீங்கள் சொல்வதை நான் கவனமாகக் கேட்கிறேன். உங்கள் உணர்வுகளைப் பகிர்வது மனநலத்திற்கான சிறந்த முதல் படியாகும். '
          'இதைப்பற்றி மேலும் பகிர்ந்து கொள்ள விரும்புகிறீர்களா?';
    } else if (isTanglish) {
      return 'Neenga share pannadhai naan purinjukitten. Manasula irukkardhai pesinaale paadhi stress relief aagum. '
          'Indha vishayatha pathi innum konjam solreengala?';
    }

    if (recentMood != null && checkIns7d != null && checkIns7d > 0) {
      return 'Thank you for sharing that with me. Looking at your recent check-ins ($recentMood${stressVal != null ? ', stress $stressVal/10' : ''}), taking time to put feelings into words is meaningful. What feels like the clearest next step for you—talking it through or a short Calm Flow pause?';
    }
    return 'Thank you for sharing that with me. Giving words to what you are experiencing is an impactful step toward mental clarity. '
        'I am here with you. Would you like to unpack that further, or try a gentle practice like Calm Flow?';
  }
}
