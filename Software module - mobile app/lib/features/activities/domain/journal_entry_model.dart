/// Private reflective journal entry scoped strictly to a single user UID.
class JournalEntry {
  final String id;
  final String userId;
  final String title;
  final String content;
  final String? promptUsed;
  final String? moodTag;
  final DateTime createdAt;
  final DateTime updatedAt;

  const JournalEntry({
    required this.id,
    required this.userId,
    required this.title,
    required this.content,
    this.promptUsed,
    this.moodTag,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get wasEdited => updatedAt.difference(createdAt).inSeconds >= 2;

  String get preview {
    final normalized = content.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= 120) return normalized;
    return '${normalized.substring(0, 117)}...';
  }

  JournalEntry copyWith({
    String? id,
    String? userId,
    String? title,
    String? content,
    String? promptUsed,
    String? moodTag,
    bool clearPromptUsed = false,
    bool clearMoodTag = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return JournalEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      content: content ?? this.content,
      promptUsed: clearPromptUsed ? null : (promptUsed ?? this.promptUsed),
      moodTag: clearMoodTag ? null : (moodTag ?? this.moodTag),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'content': content,
      if (promptUsed != null && promptUsed!.trim().isNotEmpty)
        'promptUsed': promptUsed,
      if (moodTag != null && moodTag!.trim().isNotEmpty) 'moodTag': moodTag,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory JournalEntry.fromMap(Map<String, dynamic> map) {
    final created = map['createdAt'] != null
        ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
        : DateTime.now();
    final updated = map['updatedAt'] != null
        ? DateTime.tryParse(map['updatedAt'].toString()) ?? created
        : created;
    return JournalEntry(
      id: map['id']?.toString() ?? 'jrn_${created.microsecondsSinceEpoch}',
      userId: map['userId']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Untitled Reflection',
      content: map['content']?.toString() ?? '',
      promptUsed: map['promptUsed']?.toString(),
      moodTag: map['moodTag']?.toString(),
      createdAt: created,
      updatedAt: updated,
    );
  }
}
