import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import 'garden_webgl_controller.dart';

class GardenWebGLView extends StatefulWidget {
  final GardenWebGLController controller;
  final Map<String, dynamic> initialState;
  final ValueChanged<Map<String, dynamic>> onSceneEvent;

  static bool get isSupported => true;

  const GardenWebGLView({
    super.key,
    required this.controller,
    required this.initialState,
    required this.onSceneEvent,
  });

  @override
  State<GardenWebGLView> createState() => _GardenWebGLViewState();
}

class _GardenWebGLViewState extends State<GardenWebGLView> {
  static int _nextViewId = 0;
  late final String _viewType;
  web.HTMLIFrameElement? _iframe;
  late final web.EventListener _messageListener;

  @override
  void initState() {
    super.initState();
    _viewType = 'mindtwin-garden-webgl-${_nextViewId++}';

    widget.controller.sendState(widget.initialState);
    widget.controller.attach((cmd) {
      final win = _iframe?.contentWindow;
      if (win == null) return;
      final payload = jsonEncode({'target': 'mindtwin-garden3d', ...cmd});
      win.postMessage(payload.toJS, '*'.toJS);
    });

    _messageListener = ((web.Event event) {
      if (event.type != 'message') return;
      final msgEvent = event as web.MessageEvent;
      final raw = msgEvent.data;
      if (raw == null) return;
      final dartVal = raw.dartify();
      if (dartVal is! String) return;
      try {
        final decoded = jsonDecode(dartVal);
        if (decoded is Map<String, dynamic> &&
            decoded['source'] == 'mindtwin-garden3d') {
          final payload = decoded['payload'];
          if (payload is Map<String, dynamic>) {
            if (payload['type'] == 'ready') {
              widget.controller.markReady();
            } else {
              widget.onSceneEvent(payload);
            }
          }
        }
      } catch (_) {}
    }).toJS;

    web.window.addEventListener('message', _messageListener);

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = 'assets/assets/garden3d/garden_scene.html'
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.touchAction = 'none'
        ..allow = 'accelerometer; autoplay';

      iframe.addEventListener(
        'load',
        ((web.Event _) {
          widget.controller.markReady();
        }).toJS,
      );
      _iframe = iframe;
      return iframe;
    });
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', _messageListener);
    widget.controller.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
