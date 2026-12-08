import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../features/video_checkins/domain/video_checkin_model.dart';
import '../media/media_file_helper.dart';
import 'firebase_config.dart';

class VideoUploadResult {
  final VideoUploadStatus status;
  final String storagePath;
  final String? message;

  const VideoUploadResult({
    required this.status,
    required this.storagePath,
    this.message,
  });
}

class PrivateVideoPlaybackSource {
  final Uri uri;
  final Map<String, String> headers;

  const PrivateVideoPlaybackSource({
    required this.uri,
    required this.headers,
  });
}

/// Authenticated client for private per-UID Firebase Storage video check-in files.
///
/// Objects are strictly stored under `users/{uid}/videoCheckIns/{checkinId}.mp4`
/// without generating public download tokens. All requests require a live
/// Firebase ID token matching `uid` and configured Firebase Storage bucket.
class FirebaseStorageService {
  @visibleForTesting
  static http.Client? testHttpClient;

  @visibleForTesting
  static String? testBucketOverride;

  static http.Client get _client => testHttpClient ?? http.Client();

  static String storagePathFor(String uid, String checkinId) =>
      'users/$uid/videoCheckIns/$checkinId.mp4';

  static String? get configuredBucket {
    if (testBucketOverride != null && testBucketOverride!.trim().isNotEmpty) {
      return testBucketOverride!.trim();
    }
    if (!FirebaseConfig.isFirebaseConfigured) return null;
    try {
      if (Firebase.apps.isNotEmpty) {
        final bucket = Firebase.app().options.storageBucket;
        if (bucket != null && bucket.trim().isNotEmpty) {
          return bucket.trim();
        }
      }
    } catch (_) {}
    return null;
  }

  static bool get isStorageReady =>
      configuredBucket != null &&
      FirebaseConfig.authInstance?.currentUser != null;

  static Future<String?> _currentIdToken(String expectedUid) async {
    final user = FirebaseConfig.authInstance?.currentUser;
    if (user == null || user.uid != expectedUid) return null;
    try {
      return await user.getIdToken(false).timeout(const Duration(seconds: 4));
    } catch (_) {
      return null;
    }
  }

  /// Uploads a private MP4 recording ONLY after the user taps Save.
  /// Never returns a fake uploaded state when Storage is unconfigured or offline.
  static Future<VideoUploadResult> uploadPrivateVideo({
    required String uid,
    required String checkinId,
    required String localFilePath,
    Uint8List? overrideBytes,
  }) async {
    final objectPath = storagePathFor(uid, checkinId);
    final bucket = configuredBucket;
    if (bucket == null || uid == 'demo_user_001' || uid == 'default_user') {
      return VideoUploadResult(
        status: VideoUploadStatus.localOnlyUnconfigured,
        storagePath: objectPath,
        message:
            'Firebase Storage bucket not configured yet. Recording kept privately on this device.',
      );
    }

    final idToken = await _currentIdToken(uid);
    if (idToken == null || idToken.isEmpty) {
      return VideoUploadResult(
        status: VideoUploadStatus.uploadFailed,
        storagePath: objectPath,
        message: 'Sign in with a valid Firebase session to sync private video.',
      );
    }

    final bytes = overrideBytes ?? await readMediaBytes(localFilePath);
    if (bytes == null || bytes.isEmpty) {
      return VideoUploadResult(
        status: VideoUploadStatus.uploadFailed,
        storagePath: objectPath,
        message: 'Recorded video file is missing or unreadable.',
      );
    }

    final encodedPath = Uri.encodeComponent(objectPath);
    final uploadUri = Uri.parse(
      'https://firebasestorage.googleapis.com/v0/b/$bucket/o?uploadType=media&name=$encodedPath',
    );

    try {
      final response = await _client
          .post(
            uploadUri,
            headers: {
              'Authorization': 'Firebase $idToken',
              'Content-Type': 'video/mp4',
            },
            body: bytes,
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['name'] == objectPath) {
            return VideoUploadResult(
              status: VideoUploadStatus.uploaded,
              storagePath: objectPath,
            );
          }
        } catch (_) {}
        return VideoUploadResult(
          status: VideoUploadStatus.uploaded,
          storagePath: objectPath,
        );
      }

      return VideoUploadResult(
        status: VideoUploadStatus.uploadFailed,
        storagePath: objectPath,
        message:
            'Cloud Storage returned HTTP ${response.statusCode}. Kept queued offline for retry.',
      );
    } catch (e) {
      return VideoUploadResult(
        status: VideoUploadStatus.uploadFailed,
        storagePath: objectPath,
        message: 'Upload paused offline ($e). Retry anytime when online.',
      );
    }
  }

  /// Resolves an authenticated private media stream source (no public URL token).
  static Future<PrivateVideoPlaybackSource?> getAuthenticatedPlaybackSource({
    required String uid,
    required String storagePath,
  }) async {
    final bucket = configuredBucket;
    if (bucket == null || storagePath.trim().isEmpty) return null;
    final idToken = await _currentIdToken(uid);
    if (idToken == null || idToken.isEmpty) return null;

    final encodedPath = Uri.encodeComponent(storagePath);
    final uri = Uri.parse(
      'https://firebasestorage.googleapis.com/v0/b/$bucket/o/$encodedPath?alt=media',
    );
    return PrivateVideoPlaybackSource(
      uri: uri,
      headers: {'Authorization': 'Firebase $idToken'},
    );
  }

  static Future<bool> deletePrivateVideo({
    required String uid,
    required String storagePath,
  }) async {
    final bucket = configuredBucket;
    if (bucket == null || storagePath.trim().isEmpty) return false;
    final idToken = await _currentIdToken(uid);
    if (idToken == null || idToken.isEmpty) return false;

    final encodedPath = Uri.encodeComponent(storagePath);
    final uri = Uri.parse(
      'https://firebasestorage.googleapis.com/v0/b/$bucket/o/$encodedPath',
    );
    try {
      final response = await _client
          .delete(
            uri,
            headers: {'Authorization': 'Firebase $idToken'},
          )
          .timeout(const Duration(seconds: 15));
      return response.statusCode == 200 ||
          response.statusCode == 204 ||
          response.statusCode == 404;
    } catch (_) {
      return false;
    }
  }
}
