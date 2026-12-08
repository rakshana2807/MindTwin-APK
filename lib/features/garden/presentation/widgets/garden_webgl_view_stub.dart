import 'package:flutter/material.dart';
import 'garden_webgl_controller.dart';

class GardenWebGLView extends StatelessWidget {
  final GardenWebGLController controller;
  final Map<String, dynamic> initialState;
  final ValueChanged<Map<String, dynamic>> onSceneEvent;

  static bool get isSupported => false;

  const GardenWebGLView({
    super.key,
    required this.controller,
    required this.initialState,
    required this.onSceneEvent,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
