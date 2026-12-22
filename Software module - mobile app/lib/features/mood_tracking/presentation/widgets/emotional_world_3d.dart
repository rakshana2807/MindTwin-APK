import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/mood_assessment_models.dart';

class EmotionalWorldAtmosphere {
  final Color topColor;
  final Color midColor;
  final Color bottomColor;
  final Color accentGlow;
  final double particleSpeed;

  const EmotionalWorldAtmosphere({
    required this.topColor,
    required this.midColor,
    required this.bottomColor,
    required this.accentGlow,
    required this.particleSpeed,
  });

  static EmotionalWorldAtmosphere forMood(String? mood, {bool isDark = false}) {
    final m = (mood ?? '').toLowerCase();
    if (m == 'happy' || m == 'excited') {
      return EmotionalWorldAtmosphere(
        topColor: isDark ? const Color(0xFF2D1E08) : const Color(0xFFFEF3C7),
        midColor: isDark ? const Color(0xFF1E1B2E) : const Color(0xFFFFFBEB),
        bottomColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFE0F2FE),
        accentGlow: const Color(0xFFF59E0B),
        particleSpeed: 1.2,
      );
    }
    if (m == 'sad' || m == 'tired') {
      return EmotionalWorldAtmosphere(
        topColor: isDark ? const Color(0xFF1E1B4B) : const Color(0xFFE0E7FF),
        midColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFEEF2FF),
        bottomColor: isDark ? const Color(0xFF090D16) : const Color(0xFFF1F5F9),
        accentGlow: const Color(0xFF6366F1),
        particleSpeed: 0.55,
      );
    }
    if (m == 'anxious' || m == 'confused') {
      return EmotionalWorldAtmosphere(
        topColor: isDark ? const Color(0xFF2E1065) : const Color(0xFFF3E8FF),
        midColor: isDark ? const Color(0xFF17153B) : const Color(0xFFFAF5FF),
        bottomColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFEFF6FF),
        accentGlow: const Color(0xFF8B5CF6),
        particleSpeed: 0.85,
      );
    }
    if (m == 'angry') {
      return EmotionalWorldAtmosphere(
        topColor: isDark ? const Color(0xFF3B0D14) : const Color(0xFFFEE2E2),
        midColor: isDark ? const Color(0xFF1F1218) : const Color(0xFFFFF1F2),
        bottomColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        accentGlow: const Color(0xFFEF4444),
        particleSpeed: 1.0,
      );
    }
    if (m == 'calm') {
      return EmotionalWorldAtmosphere(
        topColor: isDark ? const Color(0xFF064E3B) : const Color(0xFFD1FAE5),
        midColor: isDark ? const Color(0xFF0F292E) : const Color(0xFFECFDF5),
        bottomColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFE0F2FE),
        accentGlow: const Color(0xFF10B981),
        particleSpeed: 0.65,
      );
    }
    return EmotionalWorldAtmosphere(
      topColor: isDark ? const Color(0xFF0C4A6E) : const Color(0xFFE0F2FE),
      midColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF0F9FF),
      bottomColor: isDark ? const Color(0xFF090D16) : const Color(0xFFF8FAFC),
      accentGlow: const Color(0xFF0EA5E9),
      particleSpeed: 0.75,
    );
  }
}

/// Renders an interactive 3D-projected constellation of floating emotion orbs
/// with mood-responsive lighting, particles, and an animated Mindy companion.
class EmotionalWorld3DSelector extends StatefulWidget {
  final String? selectedMood;
  final ValueChanged<String> onEmotionSelected;

  const EmotionalWorld3DSelector({
    super.key,
    required this.selectedMood,
    required this.onEmotionSelected,
  });

  @override
  State<EmotionalWorld3DSelector> createState() =>
      _EmotionalWorld3DSelectorState();
}

class _EmotionalWorld3DSelectorState extends State<EmotionalWorld3DSelector>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _cameraYaw = 0.0;
  double _cameraPitch = 0.28;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final atmo =
        EmotionalWorldAtmosphere.forMood(widget.selectedMood, isDark: isDark);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [atmo.topColor, atmo.midColor, atmo.bottomColor],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: atmo.accentGlow.withOpacity(isDark ? 0.35 : 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: atmo.accentGlow.withOpacity(0.18),
            blurRadius: 26,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (_, __) => CustomPaint(
                  painter: _FloatingParticlesPainter(
                    progress: _controller.value * atmo.particleSpeed,
                    glowColor: atmo.accentGlow,
                  ),
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MindyCompanionHeader(
                mood: widget.selectedMood,
                isThinking: false,
                subtitle: 'Drag to rotate 3D space • Tap an emotion orb',
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onPanStart: (_) => setState(() => _isDragging = true),
                onPanUpdate: (details) {
                  setState(() {
                    _cameraYaw += details.delta.dx * 0.012;
                    _cameraPitch =
                        (_cameraPitch + details.delta.dy * 0.01).clamp(-0.65, 0.85);
                  });
                },
                onPanEnd: (_) => setState(() => _isDragging = false),
                child: SizedBox(
                  height: 300,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      final autoDrift =
                          _isDragging ? 0.0 : _controller.value * 2 * math.pi * 0.25;
                      final phase = _controller.value * 2 * math.pi;
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final cx = constraints.maxWidth / 2;
                          const cy = 148.0;
                          final rx = math.min(constraints.maxWidth * 0.38, 148.0);
                          const ry = 92.0;

                          final projected = <Map<String, dynamic>>[];
                          for (int i = 0;
                              i < initialEmotionOptions.length;
                              i++) {
                            final opt = initialEmotionOptions[i];
                            // Distribute across 2 orbital rings in 3D space
                            final ringAngle =
                                (2 * math.pi * i / initialEmotionOptions.length) +
                                    _cameraYaw +
                                    autoDrift;
                            final elev = (i.isEven ? 0.36 : -0.34);
                            final x = rx * math.cos(ringAngle) * math.cos(elev);
                            final z = rx * math.sin(ringAngle) * math.cos(elev);
                            final yRaw = ry * math.sin(elev) +
                                z * math.sin(_cameraPitch) * 0.55;
                            final floatY = math.sin(phase + i * 0.85) * 4.5;
                            final isSelected = widget.selectedMood == opt.label;

                            // Smooth camera pull forward when selected
                            final zEffective = isSelected ? rx * 0.95 : z;
                            final depthNorm =
                                ((zEffective + rx) / (2 * rx)).clamp(0.0, 1.0);
                            final scale = isSelected
                                ? 1.18
                                : (0.76 + 0.32 * depthNorm);

                            projected.add({
                              'opt': opt,
                              'x': cx + x,
                              'y': cy + yRaw + floatY,
                              'z': zEffective,
                              'scale': scale,
                              'isSelected': isSelected,
                              'tilt': math.cos(phase + i * 0.7) * 0.08,
                            });
                          }

                          projected.sort((a, b) =>
                              (a['z'] as double).compareTo(b['z'] as double));

                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // Subtle 3D orbital horizon ring
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: CustomPaint(
                                    painter: _OrbitalRingPainter(
                                      glowColor: atmo.accentGlow,
                                      pitch: _cameraPitch,
                                    ),
                                  ),
                                ),
                              ),
                              for (final p in projected)
                                _buildPositionedOrb(p, isDark),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPositionedOrb(Map<String, dynamic> p, bool isDark) {
    final opt = p['opt'] as InitialEmotionOption;
    final scale = p['scale'] as double;
    final isSelected = p['isSelected'] as bool;
    final orbSize = 76.0 * scale;

    return AnimatedPositioned(
      duration: Duration(milliseconds: _isDragging ? 0 : 280),
      curve: Curves.easeOutCubic,
      left: (p['x'] as double) - orbSize / 2,
      top: (p['y'] as double) - orbSize / 2,
      child: _Floating3DEmotionOrb(
        option: opt,
        isSelected: isSelected,
        floatOffset: 0,
        tiltAngle: p['tilt'] as double,
        size: orbSize,
        isDark: isDark,
        onTap: () {
          // Smooth camera transition centering the selected orb
          final idx = initialEmotionOptions.indexOf(opt);
          final targetAngle =
              -(2 * math.pi * idx / initialEmotionOptions.length) +
                  math.pi / 2;
          setState(() {
            _cameraYaw = targetAngle;
          });
          widget.onEmotionSelected(opt.label);
        },
      ),
    );
  }
}

class _OrbitalRingPainter extends CustomPainter {
  final Color glowColor;
  final double pitch;

  _OrbitalRingPainter({required this.glowColor, required this.pitch});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = glowColor.withOpacity(0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, 148),
      width: math.min(size.width * 0.78, 300),
      height: (math.sin(pitch).abs() * 110 + 36).clamp(36, 150),
    );
    canvas.drawOval(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _OrbitalRingPainter oldDelegate) =>
      oldDelegate.glowColor != glowColor || oldDelegate.pitch != pitch;
}

class _Floating3DEmotionOrb extends StatelessWidget {
  final InitialEmotionOption option;
  final bool isSelected;
  final double floatOffset;
  final double tiltAngle;
  final double size;
  final bool isDark;
  final VoidCallback onTap;

  const _Floating3DEmotionOrb({
    required this.option,
    required this.isSelected,
    required this.floatOffset,
    required this.tiltAngle,
    required this.size,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final baseColor = Color(option.colorHex);
    return Transform.translate(
      offset: Offset(0, floatOffset),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0015)
          ..rotateY(tiltAngle)
          ..scale(isSelected ? 1.08 : 1.0),
        child: GestureDetector(
          key: Key('emotion_orb_${option.label}'),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            width: size,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.35, -0.4),
                radius: 0.95,
                colors: [
                  Colors.white.withOpacity(isSelected ? 0.95 : 0.85),
                  baseColor.withOpacity(isSelected ? 0.34 : 0.18),
                  baseColor.withOpacity(isSelected ? 0.50 : 0.28),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isSelected
                    ? baseColor
                    : Colors.white.withOpacity(isDark ? 0.24 : 0.75),
                width: isSelected ? 2.2 : 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: baseColor.withOpacity(isSelected ? 0.42 : 0.18),
                  blurRadius: isSelected ? 18 : 10,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  option.emoji,
                  style: TextStyle(fontSize: isSelected ? 28 : 25),
                ),
                const SizedBox(height: 4),
                Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MindyCompanionHeader extends StatefulWidget {
  final String? mood;
  final bool isThinking;
  final String subtitle;

  const MindyCompanionHeader({
    super.key,
    required this.mood,
    required this.isThinking,
    required this.subtitle,
  });

  @override
  State<MindyCompanionHeader> createState() => _MindyCompanionHeaderState();
}

class _MindyCompanionHeaderState extends State<MindyCompanionHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final atmo = EmotionalWorldAtmosphere.forMood(widget.mood, isDark: isDark);

    return Row(
      children: [
        AnimatedBuilder(
          animation: _pulse,
          builder: (_, __) {
            final scale = 1.0 + _pulse.value * 0.08;
            return Transform.scale(
              scale: scale,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.3, -0.35),
                    colors: [
                      Colors.white,
                      atmo.accentGlow.withOpacity(0.85),
                      atmo.accentGlow,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: atmo.accentGlow.withOpacity(0.42),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Icon(
                  widget.isThinking
                      ? Icons.auto_awesome_rounded
                      : Icons.spa_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            );
          },
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.isThinking ? 'Mindy is reflecting with you...' : 'Mindy Companion',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.white70 : const Color(0xFF475569),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FloatingParticlesPainter extends CustomPainter {
  final double progress;
  final Color glowColor;

  _FloatingParticlesPainter({
    required this.progress,
    required this.glowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    const count = 16;
    for (int i = 0; i < count; i++) {
      final seed = i * 1.73;
      final x = ((math.sin(seed + progress * 2 * math.pi * 0.35) + 1) * 0.5) *
          size.width;
      final y = ((math.cos(seed * 1.4 - progress * 2 * math.pi * 0.45) + 1) *
              0.5) *
          size.height;
      final radius = 2.0 + (i % 4) * 1.4;
      paint.color = glowColor.withOpacity(0.10 + (i % 3) * 0.06);
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FloatingParticlesPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.glowColor != glowColor;
}
