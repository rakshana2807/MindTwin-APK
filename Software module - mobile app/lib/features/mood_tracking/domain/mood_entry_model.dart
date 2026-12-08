class MoodEntry {
  final String id;
  final String userId;
  final String mood; // Happy, Calm, Neutral, Stressed, Sad, Anxious
  final int intensity; // 1 to 10
  final int? stressLevel; // 1 to 10
  final String? notes;
  final List<String> emotionTags;
  final DateTime timestamp;

  const MoodEntry({
    required this.id,
    required this.userId,
    required this.mood,
    required this.intensity,
    this.stressLevel,
    this.notes,
    this.emotionTags = const [],
    required this.timestamp,
  });

  MoodEntry copyWith({
    String? id,
    String? userId,
    String? mood,
    int? intensity,
    int? stressLevel,
    String? notes,
    List<String>? emotionTags,
    DateTime? timestamp,
  }) {
    return MoodEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      mood: mood ?? this.mood,
      intensity: intensity ?? this.intensity,
      stressLevel: stressLevel ?? this.stressLevel,
      notes: notes ?? this.notes,
      emotionTags: emotionTags ?? this.emotionTags,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'mood': mood,
      'intensity': intensity,
      if (stressLevel != null) 'stressLevel': stressLevel,
      'notes': notes,
      'emotionTags': emotionTags,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory MoodEntry.fromMap(Map<String, dynamic> map) {
    return MoodEntry(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      mood: map['mood'] ?? 'Calm',
      intensity: (map['intensity'] as num?)?.toInt() ?? 5,
      stressLevel: (map['stressLevel'] as num?)?.toInt(),
      notes: map['notes'],
      emotionTags: (map['emotionTags'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp']) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  static List<MoodEntry> demoMoods(String userId) {
    final now = DateTime.now();
    return [
      MoodEntry(
        id: 'mood_1',
        userId: userId,
        mood: 'Calm',
        intensity: 8,
        stressLevel: 2,
        notes: 'Feeling centered after a morning walk and meditation session.',
        emotionTags: ['Peaceful', 'Grounded', 'Reflective'],
        timestamp: now.subtract(const Duration(hours: 2)),
      ),
      MoodEntry(
        id: 'mood_2',
        userId: userId,
        mood: 'Happy',
        intensity: 9,
        stressLevel: 2,
        notes: 'Had a productive coding sprint with the project team!',
        emotionTags: ['Accomplished', 'Energetic'],
        timestamp: now.subtract(const Duration(days: 1, hours: 3)),
      ),
      MoodEntry(
        id: 'mood_3',
        userId: userId,
        mood: 'Stressed',
        intensity: 6,
        stressLevel: 7,
        notes: 'Upcoming presentation deadlines are feeling a bit overwhelming.',
        emotionTags: ['Tired', 'Rushed'],
        timestamp: now.subtract(const Duration(days: 2, hours: 5)),
      ),
      MoodEntry(
        id: 'mood_4',
        userId: userId,
        mood: 'Neutral',
        intensity: 5,
        stressLevel: 4,
        notes: 'A quiet routine day.',
        emotionTags: ['Ordinary'],
        timestamp: now.subtract(const Duration(days: 3, hours: 4)),
      ),
      MoodEntry(
        id: 'mood_5',
        userId: userId,
        mood: 'Calm',
        intensity: 7,
        stressLevel: 3,
        notes: 'Good rest over the weekend.',
        emotionTags: ['Relaxed'],
        timestamp: now.subtract(const Duration(days: 4, hours: 6)),
      ),
      MoodEntry(
        id: 'mood_6',
        userId: userId,
        mood: 'Anxious',
        intensity: 5,
        stressLevel: 6,
        notes: 'Brief flutter before team sync.',
        emotionTags: ['Apprehensive'],
        timestamp: now.subtract(const Duration(days: 5, hours: 2)),
      ),
    ];
  }
}

