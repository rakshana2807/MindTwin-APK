import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'ambient_audio_web_stub.dart'
    if (dart.library.js_interop) 'ambient_audio_web.dart' as web_audio;

enum AmbientSoundMode {
  off,
  harmony,
  rain;

  String get label {
    switch (this) {
      case AmbientSoundMode.off:
        return 'Sound Off';
      case AmbientSoundMode.harmony:
        return 'Warm Harmony';
      case AmbientSoundMode.rain:
        return 'Soft Rain';
    }
  }
}

abstract class AmbientAudioBridge {
  Future<void> start(AmbientSoundMode mode);
  Future<void> setPaused(bool paused);
  Future<void> stop();
}

class PlatformAmbientAudioBridge implements AmbientAudioBridge {
  static const MethodChannel _channel =
      MethodChannel('com.mindtwin.ai/ambient_audio');

  @override
  Future<void> start(AmbientSoundMode mode) async {
    if (mode == AmbientSoundMode.off) {
      await stop();
      return;
    }
    if (kIsWeb) {
      await web_audio.startWebAmbient(mode.name);
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('startAmbient', {'mode': mode.name});
    } catch (_) {}
  }

  @override
  Future<void> setPaused(bool paused) async {
    if (kIsWeb) {
      await web_audio.setWebAmbientPaused(paused);
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('setPaused', {'paused': paused});
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    if (kIsWeb) {
      await web_audio.stopWebAmbient();
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('stopAmbient');
    } catch (_) {}
  }
}

class AmbientAudioService {
  static AmbientAudioBridge _bridge = PlatformAmbientAudioBridge();

  static AmbientAudioBridge get bridge => _bridge;

  @visibleForTesting
  static void setBridgeForTesting(AmbientAudioBridge mockBridge) {
    _bridge = mockBridge;
  }

  @visibleForTesting
  static void resetBridge() {
    _bridge = PlatformAmbientAudioBridge();
  }
}
