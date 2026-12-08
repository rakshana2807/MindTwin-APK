import '../../features/video_checkins/domain/video_checkin_model.dart';
import '../services/firebase/firebase_storage_service.dart';
import '../services/firebase/firestore_service.dart';
import '../services/media/media_file_helper.dart';
import '../services/media/video_capture_service.dart';

class VideoCheckinRepository {
  Future<List<VideoCheckinRecord>> getVideoCheckins(String userId) async {
    final raw = await FirestoreService.getVideoCheckins(userId);
    return raw.map(VideoCheckinRecord.fromMap).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  /// Persists and (when configured + online) uploads a recorded Video Check-in
  /// strictly under the authenticated user's UID AFTER explicit user confirmation.
  Future<VideoCheckinRecord> saveVideoCheckin({
    required String uid,
    required String tempVideoPath,
    required int durationSeconds,
    required bool audioEnabled,
    String? writtenReflection,
    String? mood,
    int? stressLevel,
    List<String> tags = const [],
    bool transcriptionConsent = false,
    String? speechTranscription,
    bool allowInsightAndMindyUse = true,
  }) async {
    final id = 'vchk_${DateTime.now().microsecondsSinceEpoch}';
    final storagePath = FirebaseStorageService.storagePathFor(uid, id);

    // Move temporary camera cache file into app-private per-UID folder first so
    // an offline or failed upload never loses the user's saved reflection.
    final privateLocalPath = await persistPrivateVideoCopy(
          sourceTempPath: tempVideoPath,
          uid: uid,
          checkinId: id,
        ) ??
        tempVideoPath;

    final pendingRecord = VideoCheckinRecord(
      id: id,
      userId: uid,
      timestamp: DateTime.now(),
      durationSeconds: durationSeconds,
      storagePath: storagePath,
      localFilePath: privateLocalPath,
      uploadStatus: VideoUploadStatus.pendingUpload,
      audioEnabled: audioEnabled,
      writtenReflection: writtenReflection?.trim().isNotEmpty == true
          ? writtenReflection!.trim()
          : null,
      mood: mood,
      stressLevel: stressLevel,
      tags: tags,
      transcriptionConsent: transcriptionConsent,
      speechTranscription:
          transcriptionConsent && speechTranscription?.trim().isNotEmpty == true
              ? speechTranscription!.trim()
              : null,
      allowInsightAndMindyUse: allowInsightAndMindyUse,
    );

    await FirestoreService.saveVideoCheckin(uid, pendingRecord.toMap());

    // Upload only if Storage is configured and network isn't simulated offline.
    if (!FirestoreService.isCloudOfflineSimulated) {
      final uploadResult = await FirebaseStorageService.uploadPrivateVideo(
        uid: uid,
        checkinId: id,
        localFilePath: privateLocalPath,
      );

      final updated = pendingRecord.copyWith(uploadStatus: uploadResult.status);
      await FirestoreService.saveVideoCheckin(uid, updated.toMap());
      return updated;
    }

    return pendingRecord;
  }

  Future<VideoCheckinRecord> retryUpload(VideoCheckinRecord record) async {
    final localPath = record.localFilePath;
    if (localPath == null || !await mediaFileExists(localPath)) {
      return record.copyWith(uploadStatus: VideoUploadStatus.uploadFailed);
    }

    final result = await FirebaseStorageService.uploadPrivateVideo(
      uid: record.userId,
      checkinId: record.id,
      localFilePath: localPath,
    );
    final updated = record.copyWith(uploadStatus: result.status);
    await FirestoreService.saveVideoCheckin(record.userId, updated.toMap());
    return updated;
  }

  Future<void> discardUnsavedRecording(String? tempPath) async {
    await VideoCaptureService.bridge.discardTempFile(tempPath);
  }

  Future<void> deleteVideoCheckin(VideoCheckinRecord record) async {
    if (record.storagePath.isNotEmpty) {
      await FirebaseStorageService.deletePrivateVideo(
        uid: record.userId,
        storagePath: record.storagePath,
      );
    }
    await deleteMediaFile(record.localFilePath);
    await FirestoreService.deleteVideoCheckin(record.userId, record.id);
  }
}
