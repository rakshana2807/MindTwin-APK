import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../gamification/domain/gamification_models.dart';
import 'twin_webgl_controller.dart';
import 'twin_webgl_view.dart';

/// Interactive 3D Digital Twin viewport backed by Three.js + GLTFLoader.
///
/// Renders realistic female or male rigged 3D `.glb` characters matched strictly
/// to the signed-in user's registered gender (`female` -> female 3D avatar,
/// `male` -> male 3D avatar). Supports drag orbit, zoom, upper-body / full-body
/// framing toggles, and graceful loading/error/headless-test states with zero
/// cartoon illustrations.
class Twin3DViewerWidget extends StatefulWidget {
  const Twin3DViewerWidget({
    super.key,
    required this.appearance,
    required this.moodLabel,
    required this.stage,
    this.auraColor = AppColors.primary,
    this.height = 280,
    this.initialFraming = 'upper',
    this.showDetailedControls = true,
    this.borderRadius = 20,
    this.onInteractionChanged,
  });

  final CharacterAppearancePreference appearance;
  final String moodLabel;
  final int stage;
  final Color auraColor;
  final double height;
  final String initialFraming;
  final bool showDetailedControls;
  final double borderRadius;
  final ValueChanged<bool>? onInteractionChanged;

  static String modelAssetForAppearance(
    CharacterAppearancePreference appearance,
  ) {
    return appearance == CharacterAppearancePreference.male
        ? 'assets/avatars3d/male_twin.glb'
        : 'assets/avatars3d/female_twin.glb';
  }

  static String genderKeyForAppearance(
    CharacterAppearancePreference appearance,
  ) {
    return appearance == CharacterAppearancePreference.male ? 'male' : 'female';
  }

  static String displayTitleForAppearance(
    CharacterAppearancePreference appearance,
  ) {
    return appearance == CharacterAppearancePreference.male
        ? 'Male 3D Digital Twin'
        : 'Female 3D Digital Twin';
  }

  @override
  State<Twin3DViewerWidget> createState() => _Twin3DViewerWidgetState();
}

class _Twin3DViewerWidgetState extends State<Twin3DViewerWidget> {
  late final TwinWebGLController _controller;
  late String _framing;
  bool _lastDark = false;

  @override
  void initState() {
    super.initState();
    _framing = widget.initialFraming == 'full' ? 'full' : 'upper';
    _controller = TwinWebGLController()..addListener(_onControllerChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lastDark = Theme.of(context).brightness == Brightness.dark;
    _pushState();
  }

  @override
  void didUpdateWidget(covariant Twin3DViewerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appearance != widget.appearance ||
        oldWidget.moodLabel != widget.moodLabel ||
        oldWidget.stage != widget.stage) {
      _pushState();
    }
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _pushState() {
    _controller.setState(
      gender: Twin3DViewerWidget.genderKeyForAppearance(widget.appearance),
      mood: widget.moodLabel,
      stage: widget.stage,
      framing: _framing,
      dark: _lastDark,
    );
  }

  void _setFraming(String mode) {
    if (_framing == mode) return;
    setState(() => _framing = mode);
    _controller.setFraming(mode);
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final genderKey = Twin3DViewerWidget.genderKeyForAppearance(widget.appearance);
    final studioBg = isDark
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF172740), Color(0xFF0E1A2D)],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF6FAFF), Color(0xFFE3EFFB)],
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      clipBehavior: Clip.hardEdge,
      child: Container(
        height: widget.height,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: studioBg,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: widget.auraColor.withOpacity(isDark ? 0.35 : 0.25),
            width: 1.2,
          ),
        ),
        child: Column(
          children: [
            // Header strip positioned outside the WebGL surface for reliable taps
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: widget.auraColor.withOpacity(isDark ? 0.24 : 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _controller.hasError
                                ? AppColors.errorRed
                                : (_controller.isLoaded
                                    ? AppColors.accentMintDark
                                    : widget.auraColor),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          genderKey == 'male' ? '3D Male Twin' : '3D Female Twin',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (TwinWebGLView.isSupported)
                    Flexible(
                      child: Text(
                        'Drag to rotate',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 3D Model Canvas Area
            Expanded(
              child: _buildViewportContent(isDark, genderKey),
            ),

            // Interactive Camera Controls Bar (outside the WebGL iframe/webview)
            Container(
              padding: const EdgeInsets.fromLTRB(10, 5, 10, 7),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.black.withOpacity(0.18)
                    : Colors.white.withOpacity(0.68),
                border: Border(
                  top: BorderSide(
                    color: widget.auraColor.withOpacity(isDark ? 0.16 : 0.14),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Flexible(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _FramingButton(
                          label: 'Portrait',
                          selected: _framing == 'upper',
                          accent: widget.auraColor,
                          isDark: isDark,
                          onTap: () => _setFraming('upper'),
                        ),
                        _FramingButton(
                          label: 'Full Body',
                          selected: _framing == 'full',
                          accent: widget.auraColor,
                          isDark: isDark,
                          onTap: () => _setFraming('full'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (widget.showDetailedControls) ...[
                    _IconActionChip(
                      icon: Icons.remove_rounded,
                      tooltip: 'Zoom out',
                      isDark: isDark,
                      onTap: () => _controller.zoom(0.28),
                    ),
                    const SizedBox(width: 4),
                    _IconActionChip(
                      icon: Icons.add_rounded,
                      tooltip: 'Zoom in',
                      isDark: isDark,
                      onTap: () => _controller.zoom(-0.28),
                    ),
                    const SizedBox(width: 4),
                  ],
                  _IconActionChip(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Reset angle',
                    isDark: isDark,
                    onTap: _controller.resetCamera,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewportContent(bool isDark, String genderKey) {
    if (!TwinWebGLView.isSupported) {
      // Non-cartoon structural 3D fallback for unit/widget test VMs
      return LayoutBuilder(
        key: ValueKey('twin_3d_vm_placeholder_$genderKey'),
        builder: (context, constraints) {
          final isCompact = constraints.maxHeight < 155;
          final orbSize = isCompact ? 42.0 : 64.0;
          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isCompact ? 8 : 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: orbSize,
                    height: orbSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.auraColor.withOpacity(0.16),
                      border:
                          Border.all(color: widget.auraColor.withOpacity(0.4)),
                    ),
                    child: Icon(
                      Icons.view_in_ar_rounded,
                      size: isCompact ? 22 : 32,
                      color: widget.auraColor,
                    ),
                  ),
                  SizedBox(height: isCompact ? 6 : 10),
                  Text(
                    Twin3DViewerWidget.displayTitleForAppearance(
                        widget.appearance),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isCompact ? 12.5 : 13.5,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Model: ${Twin3DViewerWidget.modelAssetForAppearance(widget.appearance)}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    if (_controller.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 30,
                color: AppColors.warningOrange,
              ),
              const SizedBox(height: 8),
              Text(
                _controller.errorMessage ?? 'Unable to initialize 3D avatar.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pushState,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Reload 3D Avatar'),
              ),
            ],
          ),
        ),
      );
    }

    return TwinWebGLView(
      controller: _controller,
      onInteractionChanged: widget.onInteractionChanged,
    );
  }
}

class _FramingButton extends StatelessWidget {
  const _FramingButton({
    required this.label,
    required this.selected,
    required this.accent,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? accent
              : (isDark
                  ? Colors.white.withOpacity(0.08)
                  : Colors.white.withOpacity(0.85)),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? accent
                : (isDark ? AppColors.darkDivider : const Color(0xFFD5D7E6)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected
                ? Colors.white
                : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _IconActionChip extends StatelessWidget {
  const _IconActionChip({
    required this.icon,
    required this.tooltip,
    required this.isDark,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withOpacity(0.08)
                : Colors.white.withOpacity(0.85),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isDark ? AppColors.darkDivider : const Color(0xFFD5D7E6),
            ),
          ),
          child: Icon(
            icon,
            size: 14,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
