class ChatMessage {
  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final String language; // 'English', 'Tamil', 'Tanglish'
  final bool isCrisisAlert;
  final String? suggestedActivityId;
  final String? suggestedActivityTitle;
  final String? provider; // 'fastapi-groq', 'gemini-direct', 'offline-fallback', etc.

  const ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.language = 'English',
    this.isCrisisAlert = false,
    this.suggestedActivityId,
    this.suggestedActivityTitle,
    this.provider,
  });

  bool get isFallback {
    if (isUser) return false;
    final p = provider?.toLowerCase() ?? '';
    return p == 'offline-fallback' || p.contains('contextual');
  }

  String? get sourceLabel {
    if (isUser || provider == null) return null;
    final p = provider!.toLowerCase();
    if (p == 'safety-protocol') return 'Safety Support';
    if (p == 'connection-error') return 'Connection Error';
    if (p == 'offline-fallback') return 'Offline Fallback';
    if (p.contains('contextual')) return 'Built-in Companion';
    if (p.contains('gemini') || p.contains('groq')) return 'Live AI';
    return null;
  }

  ChatMessage copyWith({
    String? id,
    String? text,
    bool? isUser,
    DateTime? timestamp,
    String? language,
    bool? isCrisisAlert,
    String? suggestedActivityId,
    String? suggestedActivityTitle,
    String? provider,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      text: text ?? this.text,
      isUser: isUser ?? this.isUser,
      timestamp: timestamp ?? this.timestamp,
      language: language ?? this.language,
      isCrisisAlert: isCrisisAlert ?? this.isCrisisAlert,
      suggestedActivityId: suggestedActivityId ?? this.suggestedActivityId,
      suggestedActivityTitle:
          suggestedActivityTitle ?? this.suggestedActivityTitle,
      provider: provider ?? this.provider,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'text': text,
      'isUser': isUser,
      'timestamp': timestamp.toIso8601String(),
      'language': language,
      'isCrisisAlert': isCrisisAlert,
      'suggestedActivityId': suggestedActivityId,
      'suggestedActivityTitle': suggestedActivityTitle,
      if (provider != null) 'provider': provider,
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: map['id'] ?? '',
      text: map['text'] ?? '',
      isUser: map['isUser'] ?? false,
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp']) ?? DateTime.now()
          : DateTime.now(),
      language: map['language'] ?? 'English',
      isCrisisAlert: map['isCrisisAlert'] ?? false,
      suggestedActivityId: map['suggestedActivityId'],
      suggestedActivityTitle: map['suggestedActivityTitle'],
      provider: map['provider']?.toString(),
    );
  }

  static List<ChatMessage> initialGreeting(String userName, String language) {
    String greeting;
    String? activityId;
    String? activityTitle;

    final lower = language.toLowerCase();
    final isTanglish = lower.contains('tanglish');
    final isTamil = !isTanglish && lower.contains('tamil');

    if (isTamil) {
      greeting =
          'வணக்கம் $userName! நான் மின்டி (Mindy). உங்கள் மன அமைதி மற்றும் நலத்திற்கான AI தோழி. நீங்கள் இன்று எப்படி உணர்கிறீர்கள்? நாம் பேசலாம், அல்லது அமைதியான மூச்சுப்பயிற்சி செய்யலாம்.';
      activityId = 'calm-flow';
      activityTitle = 'Calm Flow';
    } else if (isTanglish) {
      greeting =
          'Vanakkam $userName! Naan Mindy, unga personal wellness companion. Innaiku unga mood epdi irukku? Need someone to chat with or relax-aa oru breathing practice pannalaama?';
      activityId = 'calm-flow';
      activityTitle = 'Calm Flow';
    } else {
      greeting =
          'Hello $userName! I\'m Mindy, your personal wellness companion. How are you feeling today? I\'m here to listen, support, or guide you through a gentle breathing practice whenever you need.';
      activityId = 'calm-flow';
      activityTitle = 'Calm Flow';
    }

    return [
      ChatMessage(
        id: 'welcome_1',
        text: greeting,
        isUser: false,
        timestamp: DateTime.now(),
        language: language,
        suggestedActivityId: activityId,
        suggestedActivityTitle: activityTitle,
      ),
    ];
  }
}
