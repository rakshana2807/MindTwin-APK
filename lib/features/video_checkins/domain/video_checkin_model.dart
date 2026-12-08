enum VideoUploadStatus {
  pendingUpload,
  uploaded,
  uploadFailed,
  localOnlyUnconfigured;

  String get label {
    switch (this) {
      case VideoUploadStatus.pendingUpload:
        return 'Pending Upload';
      case VideoUploadStatus.uploaded:
        return 'Private Cloud Synced';
      case VideoUploadStatus.uploadFailed:
        return 'Upload Retry Needed';
      case VideoUploadStatus.localOnlyUnconfigured:
        return 'Saved Locally (Storage Not Configured)';
    }
  }

  static VideoUploadStatus fromString(String? raw) {
    switch (raw) {
      case 'uploaded':
        return VideoUploadStatus.uploaded;
      case 'uploadFailed':
      case 'upload_failed':
        return VideoUploadStatus.uploadFailed;
      case 'localOnlyUnconfigured':
      case 'local_only_unconfigured':
        return VideoUploadStatus.localOnlyUnconfigured;
      default:
        return VideoUploadStatus.pendingUpload;
    }
  }
}

class VideoCheckinRecord {
  final String id;
  final String userId;
  final DateTime timestamp;
  final int durationSeconds;
  final String storagePath;
  final String? localFilePath;
  final VideoUploadStatus uploadStatus;
  final bool audioEnabled;
  final String? writtenReflection;
  final String? mood;
  final int? stressLevel;
  final List<String> tags;
  final bool transcriptionConsent;
  final String? speechTranscription;
  final bool allowInsightAndMindyUse;

  const VideoCheckinRecord({
    required this.id,
    required this.userId,
    required this.timestamp,
    required this.durationSeconds,
    required this.storagePath,
    this.localFilePath,
    this.uploadStatus = VideoUploadStatus.pendingUpload,
    this.audioEnabled = true,
    this.writtenReflection,
    this.mood,
    this.stressLevel,
    this.tags = const [],
    this.transcriptionConsent = false,
    this.speechTranscription,
    this.allowInsightAndMindyUse = true,
  });

  String? get permittedTranscript =>
      transcriptionConsent &&
              speechTranscription != null &&
              speechTranscription!.trim().isNotEmpty
          ? speechTranscription!.trim()
          : null;

  String get formattedDuration {
    final m = durationSeconds ~/ 60;
    final s = durationSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  VideoCheckinRecord copyWith({
    String? id,
    String? userId,
    DateTime? timestamp,
    int? durationSeconds,
    String? storagePath,
    String? localFilePath,
    bool clearLocalFilePath = false,
    VideoUploadStatus? uploadStatus,
    bool? audioEnabled,
    String? writtenReflection,
    String? mood,
    int? stressLevel,
    List<String>? tags,
    bool? transcriptionConsent,
    String? speechTranscription,
    bool? allowInsightAndMindyUse,
  }) {
    return VideoCheckinRecord(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      timestamp: timestamp ?? this.timestamp,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      storagePath: storagePath ?? this.storagePath,
      localFilePath:
          clearLocalFilePath ? null : (localFilePath ?? this.localFilePath),
      uploadStatus: uploadStatus ?? this.uploadStatus,
      audioEnabled: audioEnabled ?? this.audioEnabled,
      writtenReflection: writtenReflection ?? this.writtenReflection,
      mood: mood ?? this.mood,
      stressLevel: stressLevel ?? this.stressLevel,
      tags: tags ?? this.tags,
      transcriptionConsent: transcriptionConsent ?? this.transcriptionConsent,
      speechTranscription: speechTranscription ?? this.speechTranscription,
      allowInsightAndMindyUse:
          allowInsightAndMindyUse ?? this.allowInsightAndMindyUse,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'timestamp': timestamp.toIso8601String(),
      'durationSeconds': durationSeconds,
      'storagePath': storagePath,
      if (localFilePath != null) 'localFilePath': localFilePath,
      'uploadStatus': uploadStatus.name,
      'audioEnabled': audioEnabled,
      if (writtenReflection != null) 'writtenReflection': writtenReflection,
      if (mood != null) 'mood': mood,
      if (stressLevel != null) 'stressLevel': stressLevel,
      'tags': tags,
      'transcriptionConsent': transcriptionConsent,
      if (transcriptionConsent && speechTranscription != null)
        'speechTranscription': speechTranscription,
      'allowInsightAndMindyUse': allowInsightAndMindyUse,
    };
  }

  factory VideoCheckinRecord.fromMap(Map<String, dynamic> map) {
    final consent = map['transcriptionConsent'] == true;
    return VideoCheckinRecord(
      id: map['id']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
      storagePath: map['storagePath']?.toString() ?? '',
      localFilePath: map['localFilePath']?.toString(),
      uploadStatus:
          VideoUploadStatus.fromString(map['uploadStatus']?.toString()),
      audioEnabled: map['audioEnabled'] as bool? ?? true,
      writtenReflection: map['writtenReflection']?.toString(),
      mood: map['mood']?.toString(),
      stressLevel: (map['stressLevel'] as num?)?.toInt(),
      tags: (map['tags'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      transcriptionConsent: consent,
      speechTranscription:
          consent ? map['speechTranscription']?.toString() : null,
      allowInsightAndMindyUse: map['allowInsightAndMindyUse'] as bool? ?? true,
    );
  }
}
