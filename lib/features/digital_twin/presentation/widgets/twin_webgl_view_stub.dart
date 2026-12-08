import 'package:flutter/material.dart';
import 'twin_webgl_controller.dart';

/// Fallback stub for VM tests and targets without WebGL view support.
class TwinWebGLView extends StatelessWidget {
  const TwinWebGLView({
    super.key,
    required this.controller,
    this.onInteractionChanged,
  });

  final TwinWebGLController controller;
  final ValueChanged<bool>? onInteractionChanged;

  static bool get isSupported => false;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
