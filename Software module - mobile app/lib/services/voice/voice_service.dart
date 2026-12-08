import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class VoiceService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _isSpeechInitialized = false;
  bool _isListening = false;
  bool get isListening => _isListening;
  VoidCallback? _onListeningStopped;

  bool _isSpeaking = false;
  bool get isSpeaking => _isSpeaking;

  VoiceService() {
    _initTts();
  }

  void _initTts() async {
    try {
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(1.0);
      _tts.setStartHandler(() {
        _isSpeaking = true;
      });
      _tts.setCompletionHandler(() {
        _isSpeaking = false;
      });
      _tts.setErrorHandler((msg) {
        _isSpeaking = false;
      });
    } catch (_) {}
  }

  Future<bool> initializeSpeech() async {
    if (_isSpeechInitialized) return true;
    try {
      if (!kIsWeb) {
        final status = await Permission.microphone.request();
        if (!status.isGranted) return false;
      }

      _isSpeechInitialized = await _speech.initialize(
        onError: (val) {
          debugPrint('STT Error: $val');
          _isListening = false;
          _onListeningStopped?.call();
        },
        onStatus: (val) {
          if (val == 'notListening' || val == 'done') {
            _isListening = false;
            _onListeningStopped?.call();
          }
        },
      );
      return _isSpeechInitialized;
    } catch (e) {
      debugPrint('Speech init failed: $e');
      return false;
    }
  }

  Future<void> startListening({
    required Function(String text) onResult,
    required String language,
    VoidCallback? onStopped,
  }) async {
    _onListeningStopped = onStopped;
    final available = await initializeSpeech();
    if (!available) {
      _isListening = false;
      onStopped?.call();
      return;
    }

    _isListening = true;

    // Locale ID for speech recognition
    String localeId = 'en_US';
    if (language.toLowerCase().contains('tamil') &&
        !language.toLowerCase().contains('tanglish')) {
      localeId = 'ta_IN';
    }

    try {
      await _speech.listen(
        localeId: localeId,
        onResult: (val) {
          if (val.recognizedWords.isNotEmpty) {
            onResult(val.recognizedWords);
          }
          if (val.finalResult) {
            _isListening = false;
            _onListeningStopped?.call();
          }
        },
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
      );
    } catch (e) {
      _isListening = false;
      _onListeningStopped?.call();
      debugPrint('Start listening error: $e');
    }
  }

  Future<void> stopListening() async {
    try {
      await _speech.stop();
      _isListening = false;
    } catch (_) {}
  }

  Future<void> speakText(String text, String language) async {
    try {
      await stopSpeaking();

      // Configure TTS language
      if (language.toLowerCase().contains('tamil') &&
          !language.toLowerCase().contains('tanglish')) {
        await _tts.setLanguage('ta-IN');
      } else {
        await _tts.setLanguage('en-US');
      }

      _isSpeaking = true;
      await _tts.speak(text);
    } catch (e) {
      _isSpeaking = false;
      debugPrint('TTS speak error: $e');
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
      _isSpeaking = false;
    } catch (_) {}
  }

  void dispose() {
    _speech.stop();
    _tts.stop();
  }
}

