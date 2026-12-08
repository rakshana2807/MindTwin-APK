import '../features/mindy_chat/domain/chat_message_model.dart';
import '../services/ai/gemini_ai_service.dart';
import '../services/api/api_client.dart';
import '../services/firebase/firestore_service.dart';

class MindyChatRepository {
  final GeminiAiService _aiService;

  MindyChatRepository({GeminiAiService? aiService, ApiClient? apiClient})
      : _aiService = aiService ?? GeminiAiService(apiClient: apiClient);

  Future<List<ChatMessage>> getMessages(String userId) =>
      FirestoreService.getChatMessages(userId);

  Future<void> saveMessage(String userId, ChatMessage message) =>
      FirestoreService.saveChatMessage(userId, message);

  Future<void> clearHistory(String userId) =>
      FirestoreService.clearChatMessages(userId);

  Future<String> getAiResponse({
    required String userMessage,
    required String language,
    String? userName,
    List<ChatMessage> history = const [],
    Map<String, dynamic>? vitals,
  }) =>
      _aiService.generateMindyResponse(
        userMessage: userMessage,
        language: language,
        userName: userName,
        history: history,
        recentVitals: vitals,
      );

  Future<MindyAiResponse> getDetailedAiResponse({
    required String userMessage,
    required String language,
    String? userName,
    List<ChatMessage> history = const [],
    Map<String, dynamic>? vitals,
  }) =>
      _aiService.generateDetailedMindyResponse(
        userMessage: userMessage,
        language: language,
        userName: userName,
        history: history,
        recentVitals: vitals,
      );

  Future<String?> getApiKey() => _aiService.getApiKey();
  Future<void> setApiKey(String key) => _aiService.setApiKey(key);
}
