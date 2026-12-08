import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'media_file_helper.dart';

class CameraAvailabilityResult {
  final bool available;
  final String? message;

  const CameraAvailabilityResult({
    required this.available,
    this.message,
  });
}

class CameraPermissionOutcome {
  final bool cameraGranted;
  final bool microphoneGranted;
  final bool permanentlyDenied;
  final String? message;

  const CameraPermissionOutcome({
    required this.cameraGranted,
    required this.microphoneGranted,
    this.permanentlyDenied = false,
    this.message,
  });
}

class RecordedVideoClip {
  final String filePath;
  final int durationSeconds;

  const RecordedVideoClip({
    required this.filePath,
    required this.durationSeconds,
  });
}

abstract class VideoCaptureBridge {
  bool get isPlatformSupported;

  Future<CameraAvailabilityResult> checkAvailability();

  Future<CameraPermissionOutcome> requestPermissions({
    required bool requireMicrophone,
  });

  Future<void> initializeCamera();

  Future<void> startRecording({required bool enableAudio});

  Future<RecordedVideoClip> stopRecording();

  Future<void> discardTempFile(String? path);

  Future<void> disposeCamera();
}

class MethodChannelVideoCaptureBridge implements VideoCaptureBridge {
  static const MethodChannel _channel =
      MethodChannel('com.mindtwin.ai/video_capture');

  @override
  bool get isPlatformSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<CameraAvailabilityResult> checkAvailability() async {
    if (kIsWeb) {
      return const CameraAvailabilityResult(
        available: false,
        message:
            'Front-camera MP4 recording runs on Android/mobile devices. On Web, you can still view saved check-ins.',
      );
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const CameraAvailabilityResult(
        available: false,
        message:
            'Front-camera video check-in recording is currently configured for Android phones.',
      );
    }
    try {
      final res =
          await _channel.invokeMapMethod<String, dynamic>('checkAvailability');
      final hasFront = res?['hasFrontCamera'] == true;
      return CameraAvailabilityResult(
        available: hasFront,
        message: hasFront
            ? null
            : 'No front-facing camera was detected on this device.',
      );
    } on MissingPluginException {
      return const CameraAvailabilityResult(
        available: false,
        message: 'Camera module is unavailable in this environment.',
      );
    } catch (e) {
      return CameraAvailabilityResult(
        available: false,
        message: 'Unable to query camera hardware: $e',
      );
    }
  }

  @override
  Future<CameraPermissionOutcome> requestPermissions({
    required bool requireMicrophone,
  }) async {
    if (!isPlatformSupported) {
      return const CameraPermissionOutcome(
        cameraGranted: false,
        microphoneGranted: false,
        message: 'Camera permissions are only requested on mobile devices.',
      );
    }
    try {
      final camStatus = await Permission.camera.request();
      var micGranted = !requireMicrophone;
      var permanentlyDenied = camStatus.isPermanentlyDenied;

      if (requireMicrophone) {
        final micStatus = await Permission.microphone.request();
        micGranted = micStatus.isGranted || micStatus.isLimited;
        permanentlyDenied = permanentlyDenied || micStatus.isPermanentlyDenied;
      }

      final camGranted = camStatus.isGranted || camStatus.isLimited;
      String? message;
      if (!camGranted) {
        message = permanentlyDenied
            ? 'Camera access is permanently denied. Enable Camera permission in Android App Settings.'
            : 'Camera permission is needed to preview and record your video check-in.';
      } else if (requireMicrophone && !micGranted) {
        message =
            'Microphone access was declined. You can grant it in Settings or toggle Audio Off to record video silently.';
      }

      return CameraPermissionOutcome(
        cameraGranted: camGranted,
        microphoneGranted: micGranted,
        permanentlyDenied: permanentlyDenied,
        message: message,
      );
    } catch (e) {
      return CameraPermissionOutcome(
        cameraGranted: false,
        microphoneGranted: false,
        message: 'Permission request failed: $e',
      );
    }
  }

  @override
  Future<void> initializeCamera() async {
    if (!isPlatformSupported) {
      throw PlatformException(
        code: 'UNSUPPORTED_PLATFORM',
        message: 'Front camera preview requires an Android device.',
      );
    }
    await _channel.invokeMethod('initializeCamera');
  }

  @override
  Future<void> startRecording({required bool enableAudio}) async {
    if (!isPlatformSupported) {
      throw PlatformException(
        code: 'UNSUPPORTED_PLATFORM',
        message: 'Video recording requires an Android device.',
      );
    }
    await _channel.invokeMethod('startRecording', {'enableAudio': enableAudio});
  }

  @override
  Future<RecordedVideoClip> stopRecording() async {
    final res = await _channel.invokeMapMethod<String, dynamic>('stopRecording');
    final path = res?['path']?.toString() ?? '';
    final duration = (res?['durationSeconds'] as num?)?.toInt() ?? 1;
    if (path.isEmpty) {
      throw PlatformException(
        code: 'RECORD_MISSING',
        message: 'Recorded video clip path was empty.',
      );
    }
    return RecordedVideoClip(filePath: path, durationSeconds: duration);
  }

  @override
  Future<void> discardTempFile(String? path) async {
    if (path == null || path.trim().isEmpty) return;
    if (isPlatformSupported) {
      try {
        await _channel.invokeMethod('discardTempFile', {'path': path});
      } catch (_) {}
    }
    await deleteMediaFile(path);
  }

  @override
  Future<void> disposeCamera() async {
    if (!isPlatformSupported) return;
    try {
      await _channel.invokeMethod('disposeCamera');
    } catch (_) {}
  }
}

class VideoCaptureService {
  static VideoCaptureBridge _bridge = MethodChannelVideoCaptureBridge();

  static VideoCaptureBridge get bridge => _bridge;

  @visibleForTesting
  static void setBridgeForTesting(VideoCaptureBridge mockBridge) {
    _bridge = mockBridge;
  }

  @visibleForTesting
  static void resetBridge() {
    _bridge = MethodChannelVideoCaptureBridge();
  }
}
