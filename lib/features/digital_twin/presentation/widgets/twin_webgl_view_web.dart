import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import 'twin_webgl_controller.dart';

/// Flutter Web Three.js WebGL iframe host for the 3D Digital Twin.
class TwinWebGLView extends StatefulWidget {
  const TwinWebGLView({
    super.key,
    required this.controller,
    this.onInteractionChanged,
  });

  final TwinWebGLController controller;
  final ValueChanged<bool>? onInteractionChanged;

  static bool get isSupported => true;

  @override
  State<TwinWebGLView> createState() => _TwinWebGLViewState();
}

class _TwinWebGLViewState extends State<TwinWebGLView> {
  static int _nextViewId = 0;
  late final String _viewType;
  web.HTMLIFrameElement? _iframe;
  JSFunction? _messageListener;

  @override
  void initState() {
    super.initState();
    _viewType = 'mindtwin-twin3d-${++_nextViewId}';

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = 'assets/assets/twin3d/twin_scene.html'
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.backgroundColor = 'transparent'
        ..allowFullscreen = false;
      _iframe = iframe;
      return iframe;
    });

    final listener = ((web.MessageEvent event) {
      if (_iframe != null && event.source != _iframe!.contentWindow) return;
      final raw = event.data;
      if (raw == null || !raw.typeofEquals('string')) return;
      final str = (raw as JSString).toDart;
      try {
        final decoded = jsonDecode(str);
        if (decoded is! Map<String, dynamic>) return;
        if (decoded['source'] != 'mindtwin-twin3d') return;
        final nested = decoded['payload'];
        final Map<String, dynamic> payloadMap =
            nested is Map<String, dynamic> ? nested : decoded;
        final type = payloadMap['type']?.toString();
        if (type == 'interactionStart') {
          widget.onInteractionChanged?.call(true);
          return;
        }
        if (type == 'interactionEnd') {
          widget.onInteractionChanged?.call(false);
          return;
        }
        widget.controller.handleSceneEvent(payloadMap);
      } catch (_) {}
    }).toJS;
    _messageListener = listener;
    web.window.addEventListener('message', listener);

    widget.controller.attach(
      postMessageRunner: (encodedJson) {
        _iframe?.contentWindow?.postMessage(encodedJson.toJS, '*'.toJS);
      },
    );
  }

  @override
  void dispose() {
    if (_messageListener != null) {
      web.window.removeEventListener('message', _messageListener!);
      _messageListener = null;
    }
    _iframe?.contentWindow?.postMessage(
      jsonEncode(<String, dynamic>{
        'target': 'mindtwin-twin3d',
        'cmd': 'dispose',
      }).toJS,
      '*'.toJS,
    );
    widget.controller.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
