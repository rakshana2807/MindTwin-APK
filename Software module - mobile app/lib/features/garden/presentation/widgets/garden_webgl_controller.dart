import 'dart:convert';

class GardenWebGLController {
  void Function(Map<String, dynamic> cmd)? _dispatch;
  bool _isReady = false;
  Map<String, dynamic>? _queuedState;

  void attach(void Function(Map<String, dynamic> cmd) dispatch) {
    _dispatch = dispatch;
  }

  void detach() {
    _dispatch = null;
    _isReady = false;
  }

  void markReady() {
    _isReady = true;
    if (_queuedState != null) {
      final s = _queuedState!;
      _queuedState = null;
      sendState(s);
    }
  }

  void sendState(Map<String, dynamic> state) {
    _queuedState = state;
    if (!_isReady || _dispatch == null) return;
    _dispatch!({'cmd': 'setState', 'state': state});
  }

  void focus(double xPct, double yPct) {
    if (!_isReady || _dispatch == null) return;
    _dispatch!({'cmd': 'focus', 'x': xPct, 'y': yPct});
  }

  void zoom(double delta) {
    if (!_isReady || _dispatch == null) return;
    _dispatch!({'cmd': 'zoom', 'delta': delta});
  }

  void resetCamera() {
    if (!_isReady || _dispatch == null) return;
    _dispatch!({'cmd': 'resetCamera'});
  }

  static String encodeStateScript(Map<String, dynamic> cmd) {
    final type = cmd['cmd'];
    if (type == 'setState') {
      final jsonStr = jsonEncode(cmd['state']);
      return 'window.MindTwinAPI && window.MindTwinAPI.setState($jsonStr);';
    }
    if (type == 'focus') {
      return 'window.MindTwinAPI && window.MindTwinAPI.focus(${cmd['x']}, ${cmd['y']});';
    }
    if (type == 'zoom') {
      return 'window.MindTwinAPI && window.MindTwinAPI.zoom(${cmd['delta']});';
    }
    if (type == 'resetCamera') {
      return 'window.MindTwinAPI && window.MindTwinAPI.resetCamera();';
    }
    return '';
  }
}
