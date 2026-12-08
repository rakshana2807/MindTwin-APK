import 'dart:convert';
import 'package:flutter/foundation.dart';

/// Controller that bridges Flutter state and user interactions with the
/// standalone Three.js 3D Digital Twin WebGL scene (`assets/twin3d/twin_scene.html`).
class TwinWebGLController extends ChangeNotifier {
  void Function(String jsCode)? _jsRunner;
  void Function(String jsonMessage)? _postMessageRunner;
  bool _isReady = false;
  bool _isLoaded = false;
  bool _hasError = false;
  String? _errorMessage;
  String _loadedGender = '';
  Map<String, dynamic>? _pendingState;
  final List<String> _queuedCommands = [];

  bool get isReady => _isReady;
  bool get isLoaded => _isLoaded;
  bool get hasError => _hasError;
  String? get errorMessage => _errorMessage;
  String get loadedGender => _loadedGender;

  void attach({
    void Function(String jsCode)? jsRunner,
    void Function(String jsonMessage)? postMessageRunner,
  }) {
    _jsRunner = jsRunner;
    _postMessageRunner = postMessageRunner;
    _isReady = false;
  }

  void markReady() {
    _isReady = true;
    _hasError = false;
    _errorMessage = null;
    if (_pendingState != null) {
      _dispatchSetState(_pendingState!);
    }
    for (final cmd in _queuedCommands) {
      _sendJsonOrJs(cmd);
    }
    _queuedCommands.clear();
    notifyListeners();
  }

  void handleSceneEvent(Map<String, dynamic> event) {
    final type = event['type']?.toString();
    switch (type) {
      case 'ready':
        markReady();
        break;
      case 'modelLoaded':
        _isLoaded = true;
        _hasError = false;
        _errorMessage = null;
        _loadedGender = event['gender']?.toString() ?? _loadedGender;
        notifyListeners();
        break;
      case 'error':
        _hasError = true;
        _isLoaded = false;
        _errorMessage =
            event['message']?.toString() ?? 'Unable to render 3D avatar.';
        notifyListeners();
        break;
      case 'contextRestored':
        _hasError = false;
        _errorMessage = null;
        if (_pendingState != null) {
          _dispatchSetState(_pendingState!);
        }
        notifyListeners();
        break;
      default:
        break;
    }
  }

  void setState({
    required String gender,
    required String mood,
    required int stage,
    String framing = 'upper',
    bool dark = false,
  }) {
    final normalizedGender =
        gender == 'male' || gender == 'female' ? gender : 'female';
    final state = <String, dynamic>{
      'gender': normalizedGender,
      'mood': mood,
      'stage': stage,
      'framing': framing,
      'dark': dark,
    };
    if (normalizedGender != _loadedGender) {
      _isLoaded = false;
    }
    _pendingState = state;
    if (_isReady) {
      _dispatchSetState(state);
    }
    notifyListeners();
  }

  void setFraming(String mode) {
    final normalized = mode == 'full' ? 'full' : 'upper';
    if (_pendingState != null) {
      _pendingState = <String, dynamic>{
        ..._pendingState!,
        'framing': normalized,
      };
    }
    _sendCommand(<String, dynamic>{
      'target': 'mindtwin-twin3d',
      'cmd': 'setFraming',
      'mode': normalized,
    }, 'window.MindTwinAvatar?.setFraming(${jsonEncode(normalized)});');
  }

  void zoom(double delta) {
    _sendCommand(<String, dynamic>{
      'target': 'mindtwin-twin3d',
      'cmd': 'zoom',
      'delta': delta,
    }, 'window.MindTwinAvatar?.zoom($delta);');
  }

  void resetCamera() {
    _sendCommand(<String, dynamic>{
      'target': 'mindtwin-twin3d',
      'cmd': 'resetCamera',
    }, 'window.MindTwinAvatar?.resetCamera();');
  }

  void _dispatchSetState(Map<String, dynamic> state) {
    _sendCommand(<String, dynamic>{
      'target': 'mindtwin-twin3d',
      'cmd': 'setState',
      'state': state,
    }, 'window.MindTwinAvatar?.setState(${jsonEncode(state)});');
  }

  void _sendCommand(Map<String, dynamic> payload, String jsFallback) {
    final encoded = jsonEncode(payload);
    if (!_isReady) {
      _queuedCommands.add(encoded);
      return;
    }
    if (_postMessageRunner != null) {
      _postMessageRunner!(encoded);
    } else if (_jsRunner != null) {
      _jsRunner!(jsFallback);
    }
  }

  void _sendJsonOrJs(String encodedJson) {
    if (_postMessageRunner != null) {
      _postMessageRunner!(encodedJson);
      return;
    }
    if (_jsRunner != null) {
      final decoded = jsonDecode(encodedJson) as Map<String, dynamic>;
      final cmd = decoded['cmd']?.toString();
      if (cmd == 'setFraming') {
        _jsRunner!(
          'window.MindTwinAvatar?.setFraming(${jsonEncode(decoded['mode'])});',
        );
      } else if (cmd == 'zoom') {
        _jsRunner!('window.MindTwinAvatar?.zoom(${decoded['delta']});');
      } else if (cmd == 'resetCamera') {
        _jsRunner!('window.MindTwinAvatar?.resetCamera();');
      }
    }
  }

  void detach() {
    try {
      _jsRunner?.call('window.MindTwinAvatar?.dispose();');
    } catch (_) {}
    _jsRunner = null;
    _postMessageRunner = null;
    _isReady = false;
    _queuedCommands.clear();
  }

  @override
  void dispose() {
    detach();
    super.dispose();
  }
}
