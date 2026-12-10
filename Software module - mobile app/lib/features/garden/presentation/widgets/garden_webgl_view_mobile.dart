import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'garden_webgl_controller.dart';

class GardenWebGLView extends StatefulWidget {
  final GardenWebGLController controller;
  final Map<String, dynamic> initialState;
  final ValueChanged<Map<String, dynamic>> onSceneEvent;

  static bool get isSupported => WebViewPlatform.instance != null;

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
  WebViewController? _webViewController;

  @override
  void initState() {
    super.initState();
    if (!GardenWebGLView.isSupported) return;

    final wc = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF8EC5FC))
      ..addJavaScriptChannel(
        'MindTwinGarden',
        onMessageReceived: (JavaScriptMessage message) {
          try {
            final decoded = jsonDecode(message.message);
            if (decoded is Map<String, dynamic>) {
              if (decoded['type'] == 'ready') {
                widget.controller.markReady();
              } else {
                widget.onSceneEvent(decoded);
              }
            }
          } catch (_) {}
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            widget.controller.markReady();
          },
        ),
      );

    widget.controller.sendState(widget.initialState);
    widget.controller.attach((cmd) {
      final js = GardenWebGLController.encodeStateScript(cmd);
      if (js.isNotEmpty) {
        _webViewController?.runJavaScript(js);
      }
    });

    wc.loadFlutterAsset('assets/garden3d/garden_scene.html');
    _webViewController = wc;
  }

  @override
  void dispose() {
    widget.controller.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wc = _webViewController;
    if (wc == null) return const SizedBox.shrink();
    return WebViewWidget(
      controller: wc,
      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
      },
    );
  }
}
