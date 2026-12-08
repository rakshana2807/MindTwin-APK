/// Grounded cognitive reframe entry scoped strictly to a single user UID.
class ReframeEntry {
  final String id;
  final String userId;
  final String situationOrThought;
  final String emotion;
  final int emotionIntensity;
  final String unhelpfulThought;
  final String alternativePerspective;
  final String balancedReframe;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ReframeEntry({
    required this.id,
    required this.userId,
    required this.situationOrThought,
    required this.emotion,
    this.emotionIntensity = 5,
    required this.unhelpfulThought,
    required this.alternativePerspective,
    required this.balancedReframe,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get wasEdited => updatedAt.difference(createdAt).inSeconds >= 2;

  ReframeEntry copyWith({
    String? id,
    String? userId,
    String? situationOrThought,
    String? emotion,
    int? emotionIntensity,
    String? unhelpfulThought,
    String? alternativePerspective,
    String? balancedReframe,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ReframeEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      situationOrThought: situationOrThought ?? this.situationOrThought,
      emotion: emotion ?? this.emotion,
      emotionIntensity: emotionIntensity ?? this.emotionIntensity,
      unhelpfulThought: unhelpfulThought ?? this.unhelpfulThought,
      alternativePerspective:
          alternativePerspective ?? this.alternativePerspective,
      balancedReframe: balancedReframe ?? this.balancedReframe,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'situationOrThought': situationOrThought,
      'emotion': emotion,
      'emotionIntensity': emotionIntensity,
      'unhelpfulThought': unhelpfulThought,
      'alternativePerspective': alternativePerspective,
      'balancedReframe': balancedReframe,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory ReframeEntry.fromMap(Map<String, dynamic> map) {
    final created = map['createdAt'] != null
        ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
        : DateTime.now();
    final updated = map['updatedAt'] != null
        ? DateTime.tryParse(map['updatedAt'].toString()) ?? created
        : created;
    return ReframeEntry(
      id: map['id']?.toString() ?? 'rfr_${created.microsecondsSinceEpoch}',
      userId: map['userId']?.toString() ?? '',
      situationOrThought: map['situationOrThought']?.toString() ?? '',
      emotion: map['emotion']?.toString() ?? 'Reflective',
      emotionIntensity:
          ((map['emotionIntensity'] as num?)?.toInt() ?? 5).clamp(1, 10),
      unhelpfulThought: map['unhelpfulThought']?.toString() ?? '',
      alternativePerspective: map['alternativePerspective']?.toString() ?? '',
      balancedReframe: map['balancedReframe']?.toString() ?? '',
      createdAt: created,
      updatedAt: updated,
    );
  }
}
