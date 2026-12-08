import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'twin_webgl_controller.dart';

/// Mobile (Android / iOS) Three.js WebGL surface for the 3D Digital Twin.
///
/// Serves bundled local GLB files offline both via relative Flutter asset URLs
/// and, where `file://` WebView fetch restrictions apply on Android, via
/// chunked base64 delivery over the `MindTwinTwin` JavaScript channel.
class TwinWebGLView extends StatefulWidget {
  const TwinWebGLView({
    super.key,
    required this.controller,
    this.onInteractionChanged,
  });

  final TwinWebGLController controller;
  final ValueChanged<bool>? onInteractionChanged;

  static bool get isSupported => WebViewPlatform.instance != null;

  @override
  State<TwinWebGLView> createState() => _TwinWebGLViewState();
}

class _TwinWebGLViewState extends State<TwinWebGLView> {
  static final Map<String, String> _glbBase64Cache = <String, String>{};
  WebViewController? _webController;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    if (!TwinWebGLView.isSupported) return;

    final wc = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..addJavaScriptChannel(
        'MindTwinTwin',
        onMessageReceived: _onJsMessage,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted && !_disposed) {
              widget.controller.markReady();
            }
          },
        ),
      )
      ..loadFlutterAsset('assets/twin3d/twin_scene.html');

    _webController = wc;
    widget.controller.attach(
      jsRunner: (js) {
        if (!_disposed) {
          wc.runJavaScript(js);
        }
      },
    );
  }

  void _onJsMessage(JavaScriptMessage message) {
    if (_disposed) return;
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is! Map<String, dynamic>) return;
      final type = decoded['type']?.toString();
      if (type == 'interactionStart') {
        widget.onInteractionChanged?.call(true);
        return;
      }
      if (type == 'interactionEnd') {
        widget.onInteractionChanged?.call(false);
        return;
      }
      if (type == 'requestGlbData') {
        final gender = decoded['gender']?.toString() == 'male' ? 'male' : 'female';
        final seq = (decoded['seq'] as num?)?.toInt() ?? 1;
        _streamLocalGlbToWebView(gender, seq);
        return;
      }
      widget.controller.handleSceneEvent(decoded);
    } catch (_) {}
  }

  Future<void> _streamLocalGlbToWebView(String gender, int seq) async {
    final wc = _webController;
    if (wc == null || _disposed) return;
    try {
      String? b64 = _glbBase64Cache[gender];
      if (b64 == null) {
        final assetPath = gender == 'male'
            ? 'assets/avatars3d/male_twin.glb'
            : 'assets/avatars3d/female_twin.glb';
        final bytes = await rootBundle.load(assetPath);
        b64 = base64Encode(bytes.buffer.asUint8List());
        _glbBase64Cache[gender] = b64;
      }
      const chunkSize = 180000;
      final total = (b64.length + chunkSize - 1) ~/ chunkSize;
      for (var i = 0; i < total; i++) {
        if (_disposed) return;
        final start = i * chunkSize;
        final end = (start + chunkSize > b64.length) ? b64.length : start + chunkSize;
        final slice = b64.substring(start, end);
        final isLast = i == total - 1;
        await wc.runJavaScript(
          'window.MindTwinAvatar?.pushGlbChunk($seq, $i, $total, ${jsonEncode(slice)}, $isLast);',
        );
      }
    } catch (e) {
      if (!_disposed) {
        widget.controller.handleSceneEvent(<String, dynamic>{
          'type': 'error',
          'message': 'Failed to load offline 3D avatar model.',
        });
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    widget.controller.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wc = _webController;
    if (wc == null) {
      return const SizedBox.shrink();
    }
    return WebViewWidget(controller: wc);
  }
}
