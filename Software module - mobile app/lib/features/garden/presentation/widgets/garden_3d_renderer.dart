import 'dart:math';
import 'package:flutter/material.dart';
import '../../domain/garden_models.dart';

/// Immutable 3D vector utility optimized for zero-dependency Flutter projection.
class Vec3 {
  final double x;
  final double y;
  final double z;

  const Vec3(this.x, this.y, this.z);

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;

  Vec3 cross(Vec3 o) => Vec3(
        y * o.z - z * o.y,
        z * o.x - x * o.z,
        x * o.y - y * o.x,
      );

  double get length => sqrt(x * x + y * y + z * z);

  Vec3 normalized() {
    final len = length;
    if (len < 1e-6) return const Vec3(0, 1, 0);
    return Vec3(x / len, y / len, z / len);
  }

  /// Rotates point around the vertical Y axis by [radians].
  Vec3 rotateY(double radians) {
    if (radians.abs() < 1e-4) return this;
    final c = cos(radians);
    final s = sin(radians);
    return Vec3(x * c + z * s, y, -x * s + z * c);
  }

  static Vec3 lerp(Vec3 a, Vec3 b, double t) => Vec3(
        a.x + (b.x - a.x) * t,
        a.y + (b.y - a.y) * t,
        a.z + (b.z - a.z) * t,
      );
}

/// Interactive orbit camera + ray-plane terrain picker for the 3D Digital Garden.
class GardenCamera3D {
  final double azimuth; // radians around Y axis
  final double elevation; // radians above horizon
  final double distance; // distance from center target
  final Vec3 target;

  const GardenCamera3D({
    this.azimuth = -0.46,
    this.elevation = 0.47,
    this.distance = 10.2,
    this.target = const Vec3(0, 0.35, -0.1),
  });

  GardenCamera3D copyWith({
    double? azimuth,
    double? elevation,
    double? distance,
    Vec3? target,
  }) {
    return GardenCamera3D(
      azimuth: azimuth ?? this.azimuth,
      elevation: (elevation ?? this.elevation).clamp(0.24, 1.15),
      distance: (distance ?? this.distance).clamp(3.6, 15.8),
      target: target ?? this.target,
    );
  }

  Vec3 get eye {
    final cosEl = cos(elevation);
    return target +
        Vec3(
          cosEl * sin(azimuth) * distance,
          sin(elevation) * distance,
          cosEl * cos(azimuth) * distance,
        );
  }

  Vec3 get forward => (target - eye).normalized();
  Vec3 get right => forward.cross(const Vec3(0, 1, 0)).normalized();
  Vec3 get up => right.cross(forward).normalized();

  ProjectedPoint? project(Vec3 world, Size size) {
    final rel = world - eye;
    final viewZ = rel.dot(forward);
    if (viewZ <= 0.35) return null;

    final viewX = rel.dot(right);
    final viewY = rel.dot(up);

    final focal = min(size.width, size.height) * 1.18;
    final screenX = size.width * 0.5 + (viewX / viewZ) * focal;
    final screenY = size.height * 0.56 - (viewY / viewZ) * focal;

    return ProjectedPoint(
      offset: Offset(screenX, screenY),
      depth: viewZ,
      scale: focal / viewZ,
    );
  }

  /// Intersects a screen tap ray with the undulating garden surface y = terrainHeight(x,z)
  /// via ray-marching + binary refinement and returns clamped sanctuary coordinates (8..92, 12..88).
  Offset? screenToGardenPercent(Offset tap, Size size, {bool clampToBounds = true}) {
    final focal = min(size.width, size.height) * 1.18;
    final ndcX = (tap.dx - size.width * 0.5) / focal;
    final ndcY = (size.height * 0.56 - tap.dy) / focal;

    final rayOrigin = eye;
    final rayDir = (forward + right * ndcX + up * ndcY).normalized();

    if (rayDir.y > 0.12) return null;

    double prevT = 0.6;
    Vec3? hit;
    for (double t = 0.8; t <= 26.0; t += 0.45) {
      final p = rayOrigin + rayDir * t;
      final th = GardenTerrainMath.heightAt(p.x, p.z);
      if (p.y <= th) {
        double lo = prevT;
        double hi = t;
        for (int s = 0; s < 6; s++) {
          final mid = (lo + hi) * 0.5;
          final mp = rayOrigin + rayDir * mid;
          if (mp.y <= GardenTerrainMath.heightAt(mp.x, mp.z)) {
            hi = mid;
          } else {
            lo = mid;
          }
        }
        hit = rayOrigin + rayDir * hi;
        break;
      }
      prevT = t;
    }

    if (hit == null) {
      if (rayDir.y.abs() < 1e-3) return null;
      final tPlane = (0.15 - rayOrigin.y) / rayDir.y;
      if (tPlane <= 0) return null;
      hit = rayOrigin + rayDir * tPlane;
    }

    if (!clampToBounds && (hit.x.abs() > 5.0 || hit.z.abs() > 5.0)) {
      return null;
    }

    final clampedX = hit.x.clamp(-3.95, 3.95);
    final clampedZ = hit.z.clamp(-3.95, 3.95);
    final pctX = ((clampedX + 4.3) / 8.6) * 100.0;
    final pctY = ((clampedZ + 4.3) / 8.6) * 100.0;
    return Offset(pctX.clamp(8.0, 92.0), pctY.clamp(12.0, 88.0));
  }

  static Vec3 gardenPercentToWorld(double xPct, double zPct) {
    final wx = ((xPct.clamp(5.0, 95.0)) / 100.0) * 8.6 - 4.3;
    final wz = ((zPct.clamp(5.0, 95.0)) / 100.0) * 8.6 - 4.3;
    return Vec3(wx, GardenTerrainMath.heightAt(wx, wz), wz);
  }
}

class ProjectedPoint {
  final Offset offset;
  final double depth;
  final double scale;

  const ProjectedPoint({
    required this.offset,
    required this.depth,
    required this.scale,
  });
}

/// Shared procedural heightfield so ground mesh, pathways, water pond, shadows,
/// foliage, and ray-picker align seamlessly in 3D space.
class GardenTerrainMath {
  static double heightAt(double x, double z) {
    final hillBack = max(0.0, (-z - 0.5)) * 0.23;
    final sideBerm = max(0.0, (sqrt(x * x + z * z) - 3.6)) * 0.14;
    final meadowRipple = sin(x * 0.52) * 0.11 + cos(z * 0.58) * 0.09;

    final dx = x - 2.15;
    final dz = z - 1.95;
    final pondDist = sqrt(dx * dx + dz * dz);
    final pondDip = pondDist < 1.7 ? -0.28 * (1.0 - pondDist / 1.7) : 0.0;

    return hillBack + sideBerm + meadowRipple + pondDip;
  }

  static bool isInsidePond(double x, double z) {
    final dx = (x - 2.15) * 0.92;
    final dz = (z - 1.95) * 1.12;
    return (dx * dx + dz * dz) < 1.65;
  }

  static bool isInsidePondPercent(double xPct, double yPct) {
    final w = GardenCamera3D.gardenPercentToWorld(xPct, yPct);
    return isInsidePond(w.x, w.z);
  }

  /// Clamps a plant inside valid sanctuary bounds (8..92, 12..88) and smoothly
  /// guides it along the dry stone bank if dragged into the pond basin.
  static Offset clampPlantPosition(double xPct, double yPct) {
    final nx = xPct.clamp(8.0, 92.0);
    final ny = yPct.clamp(12.0, 88.0);
    final w = GardenCamera3D.gardenPercentToWorld(nx, ny);
    if (!isInsidePond(w.x, w.z)) {
      return Offset(nx, ny);
    }

    // Push radially outside the elliptical pond bank
    double dx = (w.x - 2.15) * 0.92;
    double dz = (w.z - 1.95) * 1.12;
    final dist = sqrt(dx * dx + dz * dz);
    if (dist < 1e-4) {
      dx = -1.0;
      dz = -0.6;
    } else {
      dx /= dist;
      dz /= dist;
    }
    final outX = (2.15 + (dx * 1.38) / 0.92).clamp(-3.9, 3.9);
    final outZ = (1.95 + (dz * 1.38) / 1.12).clamp(-3.9, 3.9);
    final outPctX = ((outX + 4.3) / 8.6) * 100.0;
    final outPctY = ((outZ + 4.3) / 8.6) * 100.0;
    return Offset(outPctX.clamp(8.0, 92.0), outPctY.clamp(12.0, 88.0));
  }

  /// Distance to the meandering sandstone garden pathway curve x_path(z).
  static double pathDistance(double x, double z) {
    final pathX = -0.35 + sin(z * 0.65) * 1.05 - (z * 0.18);
    return (x - pathX).abs();
  }
}

class ProjectedHitTarget {
  final Offset center;
  final double radius;
  final double depth;
  final String kind; // 'plant', 'decor', 'pond', 'rabbit', 'bird', 'butterfly'
  final String? id;

  const ProjectedHitTarget({
    required this.center,
    required this.radius,
    required this.depth,
    required this.kind,
    this.id,
  });
}

/// Depth-sorted 3D draw primitive for genuine smooth organic garden craft.
abstract class _DrawPrimitive {
  double get depth;
  void draw(Canvas canvas);
}

class _PolyDrawOp implements _DrawPrimitive {
  final List<Offset> pts;
  @override
  final double depth;
  final Color fill;
  final Color? stroke;
  final double strokeWidth;

  _PolyDrawOp({
    required this.pts,
    required this.depth,
    required this.fill,
    this.stroke,
    this.strokeWidth = 0.6,
  });

  @override
  void draw(Canvas canvas) {
    if (pts.length < 3) return;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = fill..style = PaintingStyle.fill);
    final sColor = stroke ?? fill;
    canvas.drawPath(
      path,
      Paint()
        ..color = sColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round,
    );
  }
}

/// Shaded volumetric 3D ellipsoid/sphere puff — creates lush organic tree canopies,
/// bushes, boulders, moss clusters, and flower heads without blocky polygons.
class _ShadedSphereOp implements _DrawPrimitive {
  final Offset center;
  final double rx;
  final double ry;
  @override
  final double depth;
  final Color highlightColor;
  final Color midColor;
  final Color shadowColor;

  _ShadedSphereOp({
    required this.center,
    required this.rx,
    required this.ry,
    required this.depth,
    required this.highlightColor,
    required this.midColor,
    required this.shadowColor,
  });

  @override
  void draw(Canvas canvas) {
    if (rx < 0.8 || ry < 0.8) return;
    final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    final shader = RadialGradient(
      center: const Alignment(-0.38, -0.45),
      radius: 0.95,
      colors: [highlightColor, midColor, shadowColor],
      stops: const [0.0, 0.56, 1.0],
    ).createShader(rect);

    canvas.drawOval(rect, Paint()..shader = shader);
  }
}

/// Soft ambient occlusion ground shadow oval cast beneath trees, stones, benches, and flowers.
class _GroundShadowOp implements _DrawPrimitive {
  final Offset center;
  final double rx;
  final double ry;
  @override
  final double depth;
  final double opacity;

  _GroundShadowOp({
    required this.center,
    required this.rx,
    required this.ry,
    required this.depth,
    this.opacity = 0.24,
  });

  @override
  void draw(Canvas canvas) {
    if (rx < 1 || ry < 1) return;
    final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.fromRGBO(12, 34, 22, opacity),
          Color.fromRGBO(12, 34, 22, opacity * 0.45),
          const Color.fromRGBO(12, 34, 22, 0.0),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect);
    canvas.drawOval(rect, paint);
  }
}

/// Smooth tapered 3D curve for trunks, arching limbs, flower stems, and water arcs.
class _TaperedStemOp implements _DrawPrimitive {
  final List<Offset> pts;
  final double startWidth;
  final double endWidth;
  @override
  final double depth;
  final Color color;

  _TaperedStemOp({
    required this.pts,
    required this.startWidth,
    required this.endWidth,
    required this.depth,
    required this.color,
  });

  @override
  void draw(Canvas canvas) {
    if (pts.length < 2) return;
    final steps = pts.length - 1;
    for (int i = 0; i < steps; i++) {
      final t = i / steps;
      final w = startWidth + (endWidth - startWidth) * t;
      canvas.drawLine(
        pts[i],
        pts[i + 1],
        Paint()
          ..color = color
          ..strokeWidth = max(1.0, w)
          ..strokeCap = StrokeCap.round,
      );
    }
  }
}

class _GlowOrbOp implements _DrawPrimitive {
  final Offset center;
  final double radius;
  @override
  final double depth;
  final Color color;

  _GlowOrbOp({
    required this.center,
    required this.radius,
    required this.depth,
    required this.color,
  });

  @override
  void draw(Canvas canvas) {
    if (radius < 1.5) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withOpacity(0.0)],
        ).createShader(rect),
    );
  }
}

class Garden3DRenderer extends CustomPainter {
  /// Direct camera-space multi-point hit-tester covering bases, trunks, crowns,
  /// benches, lamps, rocks, bushes, and archways independently of frame timing.
  static ProjectedHitTarget? findClosestObjectAt({
    required Offset tap,
    required Size size,
    required GardenCamera3D camera,
    required DigitalGardenState state,
    String? preferredSelectedId,
  }) {
    final candidates = <ProjectedHitTarget>[];

    void addCandidate({
      required Vec3 anchor,
      required List<double> ySamples,
      required double worldRadius,
      required String kind,
      required String id,
    }) {
      for (final yOff in ySamples) {
        final p = camera.project(anchor + Vec3(0, yOff, 0), size);
        if (p == null) continue;
        final hitR = max(worldRadius * p.scale, 34.0);
        if ((p.offset - tap).distance <= hitR) {
          candidates.add(ProjectedHitTarget(
            center: p.offset,
            radius: hitR,
            depth: p.depth,
            kind: kind,
            id: id,
          ));
          break;
        }
      }
    }

    for (final plant in state.plants) {
      final anchor = GardenCamera3D.gardenPercentToWorld(plant.x, plant.y);
      final stageFactor = plant.growthStage == 1
          ? 0.56
          : (plant.growthStage == 2 ? 0.84 : 1.15);
      final sc = stageFactor * plant.scale;
      final samples = plant.type == PlantType.tree
          ? [0.15 * sc, 0.6 * sc, 1.05 * sc]
          : [0.12 * sc, 0.36 * sc, 0.65 * sc];
      addCandidate(
        anchor: anchor,
        ySamples: samples,
        worldRadius: 0.55 * max(0.85, sc),
        kind: 'plant',
        id: plant.id,
      );
    }

    for (final decor in state.decorations) {
      final anchor = GardenCamera3D.gardenPercentToWorld(decor.x, decor.y);
      final sc = decor.scale;
      final List<double> samples = switch (decor.type) {
        DecorationType.archway => [0.2 * sc, 0.65 * sc, 1.05 * sc],
        DecorationType.lantern => [0.18 * sc, 0.48 * sc, 0.72 * sc],
        DecorationType.windchime => [0.2 * sc, 0.52 * sc, 0.78 * sc],
        DecorationType.stone => [0.14 * sc, 0.34 * sc],
        _ => [0.16 * sc, 0.42 * sc],
      };
      addCandidate(
        anchor: anchor,
        ySamples: samples,
        worldRadius: 0.56 * max(0.9, sc),
        kind: 'decor',
        id: decor.id,
      );
    }

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => a.depth.compareTo(b.depth));
    if (preferredSelectedId != null) {
      for (final c in candidates) {
        if (c.id == preferredSelectedId &&
            (c.depth - candidates.first.depth).abs() < 1.2) {
          return c;
        }
      }
    }
    return candidates.first;
  }

  final DigitalGardenState gardenState;
  final GardenCamera3D camera;
  final double timeSeconds;
  final double wateringProgress;
  final double flowerVitality;
  final GardenPlant? selectedPlant;
  final GardenDecoration? selectedDecoration;
  final String? wateringPlantId;
  final bool butterflyActive;
  final bool birdActive;
  final bool rabbitActive;
  final bool koiActive;
  final int richnessLevel;
  final bool isEditMode;
  final bool showPondExclusionHalo;
  final Offset? placementPreviewPercent;
  final GardenPendingPlacement? pendingPlacement;
  final bool showObjectBadges;
  final bool simplified3D;
  final List<ProjectedHitTarget> hitTargetsOut;

  Garden3DRenderer({
    required this.gardenState,
    required this.camera,
    required this.timeSeconds,
    required this.wateringProgress,
    this.flowerVitality = 1.0,
    this.selectedPlant,
    this.selectedDecoration,
    this.wateringPlantId,
    this.butterflyActive = false,
    this.birdActive = false,
    this.rabbitActive = false,
    this.koiActive = false,
    this.richnessLevel = 2,
    this.isEditMode = false,
    this.showPondExclusionHalo = false,
    this.placementPreviewPercent,
    this.pendingPlacement,
    this.showObjectBadges = false,
    this.simplified3D = false,
    required this.hitTargetsOut,
  });

  Vec3 _sunDirection(GardenWeather weather) {
    switch (weather) {
      case GardenWeather.sunny:
        return const Vec3(-0.55, 0.85, 0.35).normalized();
      case GardenWeather.cloudy:
        return const Vec3(-0.35, 0.85, 0.25).normalized();
      case GardenWeather.rainy:
        return const Vec3(-0.2, 0.8, 0.2).normalized();
      case GardenWeather.evening:
        return const Vec3(0.45, 0.55, -0.45).normalized();
    }
  }

  Color _ambientTint(GardenWeather weather) {
    switch (weather) {
      case GardenWeather.sunny:
        return const Color(0xFFFFF1C1);
      case GardenWeather.cloudy:
        return const Color(0xFFE2E8F0);
      case GardenWeather.rainy:
        return const Color(0xFF94A3B8);
      case GardenWeather.evening:
        return const Color(0xFF4338CA);
    }
  }

  Color _lit(Color base, Vec3 normal, Vec3 sun, GardenWeather w, double depth,
      {double emissive = 0.0}) {
    final ndl = max(0.0, normal.dot(sun));
    final amb = w == GardenWeather.evening ? 0.34 : 0.44;
    final light = min(1.0, amb + ndl * 0.52 + emissive);
    final tint = _ambientTint(w);
    final fogFactor = w == GardenWeather.evening
        ? ((depth - 12.0) / 14.0).clamp(0.0, 0.38)
        : ((depth - 14.0) / 16.0).clamp(0.0, 0.18);
    final tintMix = w == GardenWeather.sunny ? 0.05 : 0.12;
    final baseMix = 1.0 - tintMix;

    final r = ((base.red * light * baseMix + tint.red * tintMix) * (1 - fogFactor) +
            tint.red * fogFactor)
        .round()
        .clamp(0, 255);
    final g =
        ((base.green * light * baseMix + tint.green * tintMix) * (1 - fogFactor) +
                tint.green * fogFactor)
            .round()
            .clamp(0, 255);
    final b =
        ((base.blue * light * baseMix + tint.blue * tintMix) * (1 - fogFactor) +
                tint.blue * fogFactor)
            .round()
            .clamp(0, 255);
    return Color.fromARGB(base.alpha, r, g, b);
  }

  @override
  void paint(Canvas canvas, Size size) {
    hitTargetsOut.clear();
    final weather = gardenState.weather;
    final sunDir = _sunDirection(weather);

    // 1. Atmospheric Sky + Volumetric Clouds + Misty Distant Hills
    _paintAtmosphericBackdrop(canvas, size, weather);

    final ops = <_DrawPrimitive>[];

    // 2. Organic Rounded Embankment & Undulating Lush Terrain
    _buildLushTerrain(ops, size, weather, sunDir);

    // 3. Curving Sandstone & Flagstone Walkway
    _buildSteppingPathway(ops, size, weather, sunDir);

    // 4. Natural Stone-Rimmed Living Koi & Lotus Pond
    _buildNaturalPond(ops, size, weather, sunDir);

    // 5. Ambient Meadow Foliage, Border Shrubs & Mossy Boulders (grounded framing!)
    _buildAmbientLandscaping(ops, size, weather, sunDir);

    // 6. Placed 3D Decorations (Rotate + Scale + Detailed Craft!)
    for (final decor in gardenState.decorations) {
      _buildDecoration3D(ops, decor, size, weather, sunDir);
    }

    // 7. Placed 3D Plants & Trees (Varieties, 3 Growth Stages, Rotate + Scale!)
    for (final plant in gardenState.plants) {
      _buildPlant3D(ops, plant, size, weather, sunDir);
    }

    // 8. Living Sanctuary Wildlife (Butterflies, Songbirds, Rabbit)
    _buildWildlife(ops, size, weather);

    // 9. Active 3D Watering Stream & Splash Droplets
    if (wateringPlantId != null) {
      GardenPlant? target;
      for (final p in gardenState.plants) {
        if (p.id == wateringPlantId) {
          target = p;
          break;
        }
      }
      if (target != null) {
        _buildWateringStream(ops, target, size);
      }
    }

    // Sort all 3D primitives strictly back-to-front by view depth
    ops.sort((a, b) => b.depth.compareTo(a.depth));
    for (final op in ops) {
      op.draw(canvas);
    }

    // 9B. Ghost Holographic 3D Preview for Pending Placement
    if (pendingPlacement != null) {
      _paintPendingPlacementPreview(
        canvas,
        pendingPlacement!,
        size,
        weather,
        sunDir,
      );
    }

    // 10. Edit / Placement Gizmos, Selection Halo, Identification Badges & Arrows
    _paintSelectionAndEditGizmos(canvas, size);

    // 11. Subtle Sunbeams / Rain / Starlight Foreground Atmospheric Finish
    _paintWeatherForeground(canvas, size, weather);

    // Sort tap hit targets front-to-back so closest object always captures taps
    hitTargetsOut.sort((a, b) => a.depth.compareTo(b.depth));
  }

  void _paintAtmosphericBackdrop(
    Canvas canvas,
    Size size,
    GardenWeather weather,
  ) {
    final List<Color> skyColors = switch (weather) {
      GardenWeather.sunny => [
          const Color(0xFF60A5FA),
          const Color(0xFFBAE6FD),
          const Color(0xFFFEF3C7),
        ],
      GardenWeather.cloudy => [
          const Color(0xFF64748B),
          const Color(0xFFCBD5E1),
          const Color(0xFFF1F5F9),
        ],
      GardenWeather.rainy => [
          const Color(0xFF1E293B),
          const Color(0xFF334155),
          const Color(0xFF64748B),
        ],
      GardenWeather.evening => [
          const Color(0xFF0B1120),
          const Color(0xFF1E1B4B),
          const Color(0xFF4C1D95),
        ],
    };

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: skyColors,
          stops: const [0.0, 0.56, 1.0],
        ).createShader(Offset.zero & size),
    );

    // Warm Golden Sun Halo or Silver Moon + Twinkling Stars
    if (weather == GardenWeather.sunny) {
      final sunPos = Offset(size.width * 0.16, size.height * 0.16);
      canvas.drawCircle(
        sunPos,
        size.width * 0.22,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFEF08A).withOpacity(0.42),
              const Color(0xFFFDE047).withOpacity(0.10),
              Colors.transparent,
            ],
          ).createShader(
              Rect.fromCircle(center: sunPos, radius: size.width * 0.22)),
      );
      canvas.drawCircle(sunPos, 15, Paint()..color = const Color(0xFFFEF08A));
    } else if (weather == GardenWeather.evening) {
      final moonPos = Offset(size.width * 0.82, size.height * 0.16);
      canvas.drawCircle(
        moonPos,
        52,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFE0E7FF).withOpacity(0.35),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: moonPos, radius: 52)),
      );
      canvas.drawCircle(moonPos, 15, Paint()..color = const Color(0xFFF1F5F9));
      for (int i = 0; i < 24; i++) {
        final twinkle = 0.35 + 0.6 * (0.5 + 0.5 * sin(timeSeconds * 1.9 + i));
        final sx = ((i * 67 + 19) % 100) / 100.0 * size.width;
        final sy = ((i * 41 + 11) % 45) / 100.0 * size.height;
        canvas.drawCircle(
          Offset(sx, sy),
          (i % 2 == 0) ? 1.4 : 0.9,
          Paint()..color = Colors.white.withOpacity(twinkle),
        );
      }
    }

    // Soft Drifting Clouds
    if (weather != GardenWeather.evening) {
      for (int i = 0; i < 3; i++) {
        final cx = ((size.width * (0.2 + i * 0.34) + timeSeconds * 7.5) %
                (size.width + 130)) -
            65;
        final cy = size.height * (0.11 + (i % 2) * 0.06);
        final cloudColor = weather == GardenWeather.rainy
            ? Colors.white.withOpacity(0.24)
            : Colors.white.withOpacity(0.78);
        for (int p = 0; p < 3; p++) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(cx + (p - 1) * 18.0, cy + (p == 1 ? -5 : 2)),
              width: p == 1 ? 46 : 34,
              height: p == 1 ? 26 : 20,
            ),
            Paint()..color = cloudColor,
          );
        }
      }
    }

    // Grounded Distant Misty Hills + Forest Horizon Silhouettes (anchors the valley!)
    final horizonY = size.height * 0.42;
    final farHillColor = switch (weather) {
      GardenWeather.sunny => const Color(0xFF7CB798).withOpacity(0.45),
      GardenWeather.cloudy => const Color(0xFF8AA29E).withOpacity(0.42),
      GardenWeather.rainy => const Color(0xFF475569).withOpacity(0.55),
      GardenWeather.evening => const Color(0xFF1E293B).withOpacity(0.75),
    };
    final farHill = Path()..moveTo(0, size.height);
    farHill.lineTo(0, horizonY + 18);
    farHill.quadraticBezierTo(
      size.width * 0.25,
      horizonY - 26,
      size.width * 0.52,
      horizonY + 8,
    );
    farHill.quadraticBezierTo(
      size.width * 0.78,
      horizonY + 34,
      size.width,
      horizonY - 12,
    );
    farHill.lineTo(size.width, size.height);
    farHill.close();
    canvas.drawPath(farHill, Paint()..color = farHillColor);

    final nearValleyColor = switch (weather) {
      GardenWeather.sunny => const Color(0xFF5A9A69),
      GardenWeather.cloudy => const Color(0xFF618E70),
      GardenWeather.rainy => const Color(0xFF3A5A4A),
      GardenWeather.evening => const Color(0xFF132E24),
    };
    final lowerMist = Path()..moveTo(0, size.height);
    lowerMist.lineTo(0, horizonY + 54);
    lowerMist.quadraticBezierTo(
      size.width * 0.35,
      horizonY + 32,
      size.width * 0.72,
      horizonY + 52,
    );
    lowerMist.quadraticBezierTo(
      size.width * 0.88,
      horizonY + 62,
      size.width,
      horizonY + 42,
    );
    lowerMist.lineTo(size.width, size.height);
    lowerMist.close();
    canvas.drawPath(
      lowerMist,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            nearValleyColor.withOpacity(0.55),
            nearValleyColor.withOpacity(0.95),
          ],
        ).createShader(Rect.fromLTWH(0, horizonY + 25, size.width, size.height)),
    );
  }

  void _buildLushTerrain(
    List<_DrawPrimitive> ops,
    Size size,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    final int gridN = simplified3D ? 10 : 14;
    const double minC = -4.55;
    const double maxC = 4.55;
    final double step = (maxC - minC) / gridN;

    for (int gz = 0; gz < gridN; gz++) {
      for (int gx = 0; gx < gridN; gx++) {
        final x0 = minC + gx * step;
        final x1 = x0 + step;
        final z0 = minC + gz * step;
        final z1 = z0 + step;
        final cx = (x0 + x1) * 0.5;
        final cz = (z0 + z1) * 0.5;

        // Taper corners subtly into a natural rounded garden sanctuary knoll
        final radial = sqrt(cx * cx + cz * cz);
        if (radial > 5.7) continue;

        final p00 = Vec3(x0, GardenTerrainMath.heightAt(x0, z0), z0);
        final p10 = Vec3(x1, GardenTerrainMath.heightAt(x1, z0), z0);
        final p01 = Vec3(x0, GardenTerrainMath.heightAt(x0, z1), z1);
        final p11 = Vec3(x1, GardenTerrainMath.heightAt(x1, z1), z1);

        final color = _terrainBiomeColor(cx, cz, weather);
        _emitTri(ops, p00, p01, p10, size, color, weather, sunDir);
        _emitTri(ops, p10, p01, p11, size, color, weather, sunDir);
      }
    }

    // Soft sculpted earthy moss-bank rim along outer boundary so it feels rooted
    final bankColor = weather == GardenWeather.evening
        ? const Color(0xFF1F3827)
        : const Color(0xFF426D44);
    for (int i = 0; i < gridN; i++) {
      final a = minC + i * step;
      final b = a + step;
      _emitBankSkirt(
        ops,
        Vec3(a, GardenTerrainMath.heightAt(a, maxC), maxC),
        Vec3(b, GardenTerrainMath.heightAt(b, maxC), maxC),
        -0.55,
        size,
        bankColor,
        weather,
        sunDir,
      );
      _emitBankSkirt(
        ops,
        Vec3(maxC, GardenTerrainMath.heightAt(maxC, b), b),
        Vec3(maxC, GardenTerrainMath.heightAt(maxC, a), a),
        -0.55,
        size,
        bankColor,
        weather,
        sunDir,
      );
      _emitBankSkirt(
        ops,
        Vec3(minC, GardenTerrainMath.heightAt(minC, a), a),
        Vec3(minC, GardenTerrainMath.heightAt(minC, b), b),
        -0.55,
        size,
        bankColor,
        weather,
        sunDir,
      );
    }
  }

  Color _terrainBiomeColor(double x, double z, GardenWeather weather) {
    final noise = sin(x * 1.15 + z * 0.7) * 0.5 + cos(z * 1.3 - x * 0.8) * 0.5;
    final inPond = GardenTerrainMath.isInsidePond(x, z);
    final pathDist = GardenTerrainMath.pathDistance(x, z);

    if (inPond) {
      return weather == GardenWeather.evening
          ? const Color(0xFF0E2A3A)
          : const Color(0xFF28596B);
    }
    if (pathDist < 0.58) {
      // Warm sandy garden trail bed
      return weather == GardenWeather.evening
          ? const Color(0xFF3E3830)
          : (noise > 0 ? const Color(0xFFB7A585) : const Color(0xFFA79474));
    }
    final Color healthyGrass;
    if (weather == GardenWeather.evening) {
      healthyGrass =
          noise > 0.2 ? const Color(0xFF1A4331) : const Color(0xFF143627);
    } else if (weather == GardenWeather.rainy) {
      healthyGrass =
          noise > 0.2 ? const Color(0xFF2F6F4E) : const Color(0xFF255C40);
    } else if (richnessLevel >= 3 && noise > 0.35) {
      healthyGrass = const Color(0xFF4FB866); // sunlit spring clover highlights
    } else {
      healthyGrass =
          noise > 0.0 ? const Color(0xFF429E56) : const Color(0xFF348749);
    }

    // Wilting: slightly faded green with subtle olive/khaki patches;
    // Severely Wilted: 75-85% predominantly dry brown with limited faded olive-green variation.
    final v = flowerVitality.clamp(0.0, 1.0);
    final wiltGrass = ((0.52 - v) / 0.24).clamp(0.0, 1.0);
    final severeGrass = ((0.24 - v) / 0.20).clamp(0.0, 1.0);
    if (wiltGrass <= 0.001 && severeGrass <= 0.001) return healthyGrass;

    final patchA = 0.5 + 0.5 * sin(x * 0.72 - z * 0.52) * cos(z * 0.61 + x * 0.39);
    final patchB = 0.5 + 0.5 * cos(x * 1.25 + z * 0.95);
    const fadedOlive = Color(0xFF6B7445);
    const fadedKhaki = Color(0xFF887A52);
    final wiltTone = patchA > 0.5 ? fadedKhaki : fadedOlive;
    final wiltedGrass = Color.lerp(
          healthyGrass,
          wiltTone,
          wiltGrass * (0.18 + patchA * 0.16),
        ) ??
        healthyGrass;
    if (severeGrass <= 0.001) return wiltedGrass;

    final Color severeTone;
    if (patchA > 0.82) {
      severeTone = fadedOlive;
    } else if (patchA > 0.60) {
      severeTone = const Color(0xFF9A7B56); // dusty tan
    } else if (patchA > 0.38) {
      severeTone = const Color(0xFF8A6D3B); // muted ochre
    } else if (patchB > 0.52) {
      severeTone = fadedKhaki;
    } else {
      severeTone = const Color(0xFF6E5035); // rich dried brown
    }
    final dryWeight = severeGrass * (patchA > 0.82 ? 0.64 : (0.76 + patchB * 0.12));
    return Color.lerp(wiltedGrass, severeTone, dryWeight) ?? wiltedGrass;
  }

  void _emitTri(
    List<_DrawPrimitive> ops,
    Vec3 a,
    Vec3 b,
    Vec3 c,
    Size size,
    Color baseColor,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    final pa = camera.project(a, size);
    final pb = camera.project(b, size);
    final pc = camera.project(c, size);
    if (pa == null || pb == null || pc == null) return;

    final n = (b - a).cross(c - a).normalized();
    final depth = (pa.depth + pb.depth + pc.depth) / 3.0;
    final shaded = _lit(baseColor, n, sunDir, weather, depth);

    ops.add(_PolyDrawOp(
      pts: [pa.offset, pb.offset, pc.offset],
      depth: depth,
      fill: shaded,
    ));
  }

  void _emitBankSkirt(
    List<_DrawPrimitive> ops,
    Vec3 topA,
    Vec3 topB,
    double floorY,
    Size size,
    Color color,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    final botA = Vec3(topA.x, floorY, topA.z);
    final botB = Vec3(topB.x, floorY, topB.z);
    final pta = camera.project(topA, size);
    final ptb = camera.project(topB, size);
    final pba = camera.project(botA, size);
    final pbb = camera.project(botB, size);
    if (pta == null || ptb == null || pba == null || pbb == null) return;

    final n = (topB - topA).cross(botA - topA).normalized();
    final depth = (pta.depth + ptb.depth + pba.depth + pbb.depth) * 0.25 + 0.05;
    ops.add(_PolyDrawOp(
      pts: [pta.offset, ptb.offset, pbb.offset, pba.offset],
      depth: depth,
      fill: _lit(color, n, sunDir, weather, depth),
    ));
  }

  void _buildSteppingPathway(
    List<_DrawPrimitive> ops,
    Size size,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    const int stoneCount = 11;
    for (int i = 0; i < stoneCount; i++) {
      final z = -2.4 + (i / (stoneCount - 1)) * 6.0;
      final x = -0.35 + sin(z * 0.65) * 1.05 - (z * 0.18);
      if (GardenTerrainMath.isInsidePond(x, z)) continue;

      final h = GardenTerrainMath.heightAt(x, z);
      final pos = Vec3(x, h + 0.025, z);
      final rx = 0.28 + (i % 2) * 0.06;
      final rz = 0.22 + ((i + 1) % 2) * 0.05;
      final angle = cos(z * 0.65) * 0.35;

      // Ground contact shadow + sandstone flagstone slab
      final proj = camera.project(pos, size);
      if (proj == null) continue;
      ops.add(_GroundShadowOp(
        center: proj.offset + const Offset(2, 2),
        rx: rx * proj.scale * 1.05,
        ry: rz * proj.scale * 0.62,
        depth: proj.depth + 0.02,
        opacity: 0.22,
      ));

      final stoneColor = (i % 2 == 0)
          ? const Color(0xFFE7D8C1)
          : const Color(0xFFD6C5AA);
      _addOctagonFlatDisc(
        ops,
        pos,
        rx,
        rz,
        0.045,
        angle,
        stoneColor,
        size,
        weather,
        sunDir,
      );
    }
  }

  void _addOctagonFlatDisc(
    List<_DrawPrimitive> ops,
    Vec3 center,
    double rx,
    double rz,
    double thickness,
    double yaw,
    Color color,
    Size size,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    final topPts = <Offset>[];
    double dSum = 0;
    for (int i = 0; i < 8; i++) {
      final a = (i / 8.0) * 2 * pi;
      final local = Vec3(cos(a) * rx, thickness, sin(a) * rz).rotateY(yaw);
      final proj = camera.project(center + local, size);
      if (proj == null) return;
      topPts.add(proj.offset);
      dSum += proj.depth;
    }
    ops.add(_PolyDrawOp(
      pts: topPts,
      depth: dSum / 8.0 - 0.02,
      fill: _lit(color, const Vec3(0, 1, 0), sunDir, weather, dSum / 8.0),
      stroke: color.withOpacity(0.45),
      strokeWidth: 0.7,
    ));
  }

  void _buildNaturalPond(
    List<_DrawPrimitive> ops,
    Size size,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    const pondCenter = Vec3(2.15, -0.05, 1.95);
    final pCenterProj = camera.project(pondCenter, size);
    if (pCenterProj != null) {
      hitTargetsOut.add(ProjectedHitTarget(
        center: pCenterProj.offset,
        radius: 1.45 * pCenterProj.scale,
        depth: pCenterProj.depth,
        kind: 'pond',
      ));
    }

    // Multi-layered translucent water polygons (outer shallow -> deep core)
    for (int layer = 0; layer < 2; layer++) {
      final scale = layer == 0 ? 1.0 : 0.66;
      final yLvl = layer == 0 ? -0.045 : -0.035;
      final pts = <Offset>[];
      double dSum = 0;
      const segs = 18;
      for (int i = 0; i < segs; i++) {
        final a = (i / segs) * 2 * pi;
        final wobble = 1.0 + 0.1 * sin(a * 3 + 0.6);
        final wx = pondCenter.x + cos(a) * 1.42 * scale * wobble;
        final wz = pondCenter.z + sin(a) * 1.15 * scale * wobble;
        final proj = camera.project(Vec3(wx, yLvl, wz), size);
        if (proj == null) return;
        pts.add(proj.offset);
        dSum += proj.depth;
      }
      final waterColor = layer == 0
          ? (weather == GardenWeather.evening
              ? const Color(0xFF155E75).withOpacity(0.92)
              : const Color(0xFF38BDF8).withOpacity(0.86))
          : (weather == GardenWeather.evening
              ? const Color(0xFF0C4A6E).withOpacity(0.95)
              : const Color(0xFF0284C7).withOpacity(0.88));
      ops.add(_PolyDrawOp(
        pts: pts,
        depth: dSum / segs - layer * 0.015,
        fill: waterColor,
      ));
    }

    // Animated Sunlight Water Caustic Shimmer & Ripple Rings
    for (int r = 0; r < 2; r++) {
      final phase = (timeSeconds * 0.35 + r * 0.5) % 1.0;
      final rad = 0.22 + phase * 0.85;
      final rippleCenter =
          camera.project(const Vec3(2.15, -0.025, 1.95), size);
      if (rippleCenter != null) {
        ops.add(_GlowOrbOp(
          center: rippleCenter.offset,
          radius: rad * rippleCenter.scale * 0.55,
          depth: rippleCenter.depth - 0.03,
          color: Colors.white.withOpacity((1.0 - phase) * 0.25),
        ));
      }
    }

    // Natural River Stone Border + Bank Reeds around the pond edge
    const int rimStones = 13;
    for (int i = 0; i < rimStones; i++) {
      final a = (i / rimStones) * 2 * pi;
      final wobble = 1.0 + 0.08 * sin(a * 3 + 0.6);
      final sx = pondCenter.x + cos(a) * 1.48 * wobble;
      final sz = pondCenter.z + sin(a) * 1.19 * wobble;
      final sy = GardenTerrainMath.heightAt(sx, sz);
      final sRad = 0.14 + (i % 3) * 0.045;
      final sColor = (i % 2 == 0)
          ? const Color(0xFF94A3B8)
          : const Color(0xFF78716C);
      _addVolumetricSphere(
        ops,
        Vec3(sx, sy + sRad * 0.45, sz),
        sRad * 1.15,
        sRad * 0.72,
        size,
        sColor,
        weather,
        castShadow: true,
      );
      if (i % 4 == 1) {
        // Bank cattail reeds
        for (int blade = -1; blade <= 1; blade++) {
          final base = Vec3(sx + blade * 0.06, sy + 0.02, sz + 0.05);
          final tip = base +
              Vec3(sin(timeSeconds * 1.8 + i) * 0.05 + blade * 0.07, 0.42, 0.03);
          _emitCurvedStem(ops, base, tip, 2.2, 1.0, const Color(0xFF15803D), size);
        }
      }
    }

    // Swimming Koi Fish
    if (gardenState.showKoi) {
      final koiSpeed = koiActive ? 1.45 : 0.6;
      final ka = timeSeconds * koiSpeed;
      final kx = pondCenter.x + cos(ka) * 0.62;
      final kz = pondCenter.z + sin(ka * 1.2) * 0.44;
      final kp = camera.project(Vec3(kx, -0.02, kz), size);
      if (kp != null) {
        ops.add(_ShadedSphereOp(
          center: kp.offset,
          rx: 0.13 * kp.scale,
          ry: 0.075 * kp.scale,
          depth: kp.depth - 0.04,
          highlightColor: const Color(0xFFFDBA74),
          midColor: const Color(0xFFF97316),
          shadowColor: const Color(0xFFC2410C),
        ));
      }
    }

    // Floating Lily Pads & 3D Water Lotus
    for (int i = 0; i < 3; i++) {
      final lx = pondCenter.x + (i == 0 ? -0.58 : (i == 1 ? 0.56 : -0.08));
      final lz = pondCenter.z + (i == 0 ? -0.35 : (i == 1 ? 0.22 : 0.55));
      _addOctagonFlatDisc(
        ops,
        Vec3(lx, -0.022, lz),
        0.22,
        0.19,
        0.015,
        i * 0.8,
        const Color(0xFF22C55E),
        size,
        weather,
        sunDir,
      );
      if (i != 2) {
        _addVolumetricSphere(
          ops,
          Vec3(lx, 0.04, lz),
          0.11,
          0.09,
          size,
          const Color(0xFFF9A8D4),
          weather,
        );
      }
    }
  }

  void _buildAmbientLandscaping(
    List<_DrawPrimitive> ops,
    Size size,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    // Rich framing bushes, pine tufts & mossy rocks around the garden perimeter
    // so it feels like a thriving living botanical clearing!
    final borderBushes = <List<double>>[
      [-3.7, -3.5, 1.05],
      [-2.3, -3.9, 0.88],
      [-0.6, -4.0, 0.95],
      [1.4, -3.8, 1.1],
      [3.1, -3.4, 0.92],
      [3.8, -1.8, 0.85],
      [-3.8, -1.5, 0.9],
      [-3.6, 1.6, 0.82],
      [-3.4, 3.2, 0.78],
    ];
    for (int i = 0; i < borderBushes.length; i++) {
      final bx = borderBushes[i][0];
      final bz = borderBushes[i][1];
      final sc = borderBushes[i][2];
      final by = GardenTerrainMath.heightAt(bx, bz);
      final anchor = Vec3(bx, by, bz);

      if (i % 3 == 0 && richnessLevel >= 2) {
        // Evergreen pine backdrop accent at back edge
        _emitVolumetricCypress(ops, anchor, sc * 1.15, size, weather);
      } else {
        // Lush multi-puff garden shrub with tiny blossoms
        _emitBushCluster(
          ops,
          anchor,
          sc * 0.72,
          size,
          weather,
          blossomTint: i % 2 == 0
              ? const Color(0xFFF9A8D4)
              : const Color(0xFFC4B5FD),
        );
      }
    }

    // Swaying Wildflower & Clover Tufts scaled by Wellness Richness
    final tuftCount = simplified3D ? 8 : (10 + richnessLevel * 5);
    for (int i = 0; i < tuftCount; i++) {
      final rx = -3.4 + ((i * 1.93) % 6.8);
      final rz = -3.2 + ((i * 2.47) % 6.4);
      if (GardenTerrainMath.isInsidePond(rx, rz)) continue;
      if (GardenTerrainMath.pathDistance(rx, rz) < 0.72) continue;

      final h = GardenTerrainMath.heightAt(rx, rz);
      final sway = sin(timeSeconds * 1.9 + i * 0.8) * 0.05;
      final base = Vec3(rx, h, rz);
      for (int b = -1; b <= 1; b++) {
        _emitCurvedStem(
          ops,
          base,
          base + Vec3(b * 0.06 + sway, 0.16 + (i % 2) * 0.05, 0.03),
          1.7,
          0.9,
          const Color(0xFF16A34A),
          size,
        );
      }
      if (richnessLevel >= 2 && i % 3 == 0) {
        final fColor = (i % 2 == 0)
            ? const Color(0xFFFDE047)
            : const Color(0xFFFBCFE8);
        _addVolumetricSphere(
          ops,
          base + Vec3(sway, 0.21, 0),
          0.055,
          0.055,
          size,
          fColor,
          weather,
        );
      }
    }
  }

  double _plantWiltAmount(GardenPlant plant) {
    final isFlowering = plant.type == PlantType.flower ||
        plant.type == PlantType.sunflower ||
        plant.type == PlantType.lavender;
    if (!isFlowering) return 0.0;
    final hash = plant.id.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7fffffff);
    final variation = 0.86 + ((hash % 100) / 100.0) * 0.28;
    return ((1.0 - flowerVitality.clamp(0.0, 1.0)) * variation).clamp(0.0, 1.0);
  }

  double _plantSevereWither(GardenPlant plant) {
    final isFlowering = plant.type == PlantType.flower ||
        plant.type == PlantType.sunflower ||
        plant.type == PlantType.lavender;
    if (!isFlowering) return 0.0;
    return ((0.24 - flowerVitality.clamp(0.0, 1.0)) / 0.22).clamp(0.0, 1.0);
  }

  Color _adaptFlowerColor(
    Color vibrant,
    double wilt, {
    double severeWither = 0.0,
    String seed = '',
  }) {
    if (wilt <= 0.001 && severeWither <= 0.001) return vibrant;
    final hsl = HSLColor.fromColor(vibrant);
    final muted = hsl
        .withSaturation((hsl.saturation * 0.42).clamp(0.10, 1.0))
        .withLightness((hsl.lightness * 0.85 + 0.04).clamp(0.28, 0.72))
        .toColor();
    final softened = Color.lerp(vibrant, muted, wilt) ?? vibrant;
    if (severeWither <= 0.001) return softened;
    const brownPalette = [
      Color(0xFF5C4033),
      Color(0xFF9C8265),
      Color(0xFF7B6352),
      Color(0xFF8F7245),
      Color(0xFFA8967D),
      Color(0xFF766E66),
    ];
    final hash = seed.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7fffffff);
    final dryBrown = brownPalette[hash % brownPalette.length];
    return Color.lerp(softened, dryBrown, severeWither) ?? softened;
  }

  Color _adaptLeafColor(
    Color vibrant,
    double wilt, {
    double severeWither = 0.0,
    String seed = '',
  }) {
    if (wilt <= 0.001 && severeWither <= 0.001) return vibrant;
    final mutedLeaf = Color.lerp(vibrant, const Color(0xFF6B8059), wilt) ?? vibrant;
    if (severeWither <= 0.001) return mutedLeaf;
    const dryLeafPalette = [
      Color(0xFF665E3D),
      Color(0xFF6E5A44),
      Color(0xFF6D675B),
    ];
    final hash = seed.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7fffffff);
    return Color.lerp(mutedLeaf, dryLeafPalette[hash % dryLeafPalette.length], severeWither) ??
        mutedLeaf;
  }

  void _buildPlant3D(
    List<_DrawPrimitive> ops,
    GardenPlant plant,
    Size size,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    final base = GardenCamera3D.gardenPercentToWorld(plant.x, plant.y);
    final rotRad = plant.rotation * pi / 180.0;
    final stageFactor = plant.growthStage == 1
        ? 0.56
        : (plant.growthStage == 2 ? 0.84 : 1.15);
    final sc = stageFactor * plant.scale;
    final wilt = _plantWiltAmount(plant);
    final severeWither = _plantSevereWither(plant);
    final swaySpeed = (1.6 - 0.8 * wilt) * (1.0 - 0.55 * severeWither);
    final swayAmp =
        (0.045 - 0.022 * wilt) * (1.0 - 0.88 * severeWither) * plant.scale;
    final sway = sin(timeSeconds * swaySpeed + plant.x * 0.14) * swayAmp;

    // Ground contact shadow + circular garden loam planter ring
    final centerProj = camera.project(base + Vec3(0, 0.35 * sc, 0), size);
    final baseProj = camera.project(base, size);
    if (centerProj != null) {
      hitTargetsOut.add(ProjectedHitTarget(
        center: centerProj.offset,
        radius: (0.48 * sc * centerProj.scale).clamp(24.0, 62.0),
        depth: centerProj.depth,
        kind: 'plant',
        id: plant.id,
      ));
    }
    if (baseProj != null) {
      ops.add(_GroundShadowOp(
        center: baseProj.offset,
        rx: 0.42 * sc * baseProj.scale,
        ry: 0.24 * sc * baseProj.scale,
        depth: baseProj.depth + 0.03,
        opacity: 0.28,
      ));
    }

    // Soft tilled garden soil circle beneath each plant
    _addOctagonFlatDisc(
      ops,
      base + const Vec3(0, 0.015, 0),
      0.26 * plant.scale,
      0.24 * plant.scale,
      0.025,
      rotRad,
      const Color(0xFF5C4033),
      size,
      weather,
      sunDir,
    );

    if (plant.growthStage == 1) {
      // Stage 1: Species-distinct tender sprout with miniature bud/leaf hint
      _emitCurvedStem(
        ops,
        base + const Vec3(0, 0.02, 0),
        base + Vec3(sway + wilt * 0.05 * sc, (0.28 - wilt * 0.07) * sc, wilt * 0.04 * sc),
        3.2 * plant.scale,
        1.6 * plant.scale,
        _adaptLeafColor(const Color(0xFF22C55E), wilt),
        size,
      );
      _addVolumetricSphere(
        ops,
        base + Vec3(-0.08 * sc + sway, (0.25 - wilt * 0.04) * sc, 0).rotateY(rotRad * 0.2),
        0.095 * sc,
        0.06 * sc,
        size,
        plant.type == PlantType.tree
            ? const Color(0xFF15803D)
            : _adaptLeafColor(const Color(0xFF4ADE80), wilt),
        weather,
      );
      _addVolumetricSphere(
        ops,
        base + Vec3(0.08 * sc + sway, (0.27 - wilt * 0.04) * sc, 0).rotateY(rotRad * 0.2),
        0.095 * sc,
        0.06 * sc,
        size,
        plant.type == PlantType.succulent
            ? const Color(0xFF14B8A6)
            : _adaptLeafColor(const Color(0xFF22C55E), wilt),
        weather,
      );
      // Small crown bud signaling exact plant type even at Stage 1
      final Color budCol = switch (plant.type) {
        PlantType.lavender => _adaptFlowerColor(const Color(0xFFA78BFA), wilt),
        PlantType.flower => _adaptFlowerColor(const Color(0xFFF9A8D4), wilt),
        PlantType.sunflower => _adaptFlowerColor(const Color(0xFFFACC15), wilt),
        PlantType.tree => '${plant.name} ${plant.variety}'.toLowerCase().contains('maple')
            ? const Color(0xFFEF4444)
            : ('${plant.name} ${plant.variety}'.toLowerCase().contains('cypress') ||
                    '${plant.name} ${plant.variety}'.toLowerCase().contains('pine')
                ? const Color(0xFF166534)
                : const Color(0xFFFBCFE8)),
        PlantType.succulent => const Color(0xFF5EEAD4),
      };
      _addVolumetricSphere(
        ops,
        base + Vec3(sway + wilt * 0.05 * sc, (0.34 - wilt * 0.08) * sc, wilt * 0.04 * sc),
        0.065 * sc * (1.0 - wilt * 0.12),
        0.065 * sc * (1.0 - wilt * 0.12),
        size,
        budCol,
        weather,
      );
      return;
    }

    switch (plant.type) {
      case PlantType.tree:
        _buildTree3D(ops, base, sc, rotRad, sway, plant, size, weather);
        break;
      case PlantType.lavender:
        _buildLavender3D(ops, base, sc, rotRad, sway, plant, size, weather);
        break;
      case PlantType.sunflower:
        _buildSunflower3D(ops, base, sc, rotRad, sway, plant, size, weather);
        break;
      case PlantType.succulent:
        _buildSucculent3D(ops, base, sc, rotRad, plant, size, weather);
        break;
      case PlantType.flower:
        _buildFlower3D(ops, base, sc, rotRad, sway, plant, size, weather);
        break;
    }
  }

  void _buildTree3D(
    List<_DrawPrimitive> ops,
    Vec3 base,
    double sc,
    double rotRad,
    double sway,
    GardenPlant plant,
    Size size,
    GardenWeather weather,
  ) {
    final varName = '${plant.name} ${plant.variety}'.toLowerCase();
    if (varName.contains('cypress') || varName.contains('pine')) {
      _emitVolumetricCypress(ops, base, sc * 1.15, size, weather);
      return;
    }

    final isMaple = varName.contains('maple');
    final trunkHeight = 0.88 * sc;
    final trunkTop = base + Vec3(sway * 0.4, trunkHeight, 0);

    // Tapered organic bark trunk & forked upper boughs
    _emitCurvedStem(
      ops,
      base + const Vec3(0, 0.02, 0),
      trunkTop,
      11.5 * sc,
      5.5 * sc,
      const Color(0xFF6B4226),
      size,
      midBend: Vec3(0.06 * sc, 0, -0.04 * sc).rotateY(rotRad),
    );
    final branchAngles = [-0.65, 0.35, 2.1, -2.2];
    for (int i = 0; i < branchAngles.length; i++) {
      final a = branchAngles[i] + rotRad;
      final bTip = trunkTop +
          Vec3(cos(a) * 0.36 * sc, 0.28 * sc, sin(a) * 0.36 * sc);
      _emitCurvedStem(
        ops,
        trunkTop - Vec3(0, 0.1 * sc, 0),
        bTip,
        4.8 * sc,
        2.4 * sc,
        const Color(0xFF784E32),
        size,
      );
    }

    // Lush Overlapping Shaded Foliage Puffs
    final Color primaryLeaf = plant.growthStage == 3
        ? (isMaple ? const Color(0xFFEF4444) : const Color(0xFFF9A8D4))
        : const Color(0xFF34D399);
    final Color accentLeaf = plant.growthStage == 3
        ? (isMaple ? const Color(0xFFF59E0B) : const Color(0xFFFBCFE8))
        : const Color(0xFF10B981);

    final puffs = <List<double>>[
      [0.0, 0.32, 0.0, 0.44],
      [-0.36, 0.18, 0.18, 0.36],
      [0.36, 0.22, -0.14, 0.37],
      [0.12, 0.14, 0.36, 0.34],
      [-0.14, 0.22, -0.34, 0.35],
      [0.0, 0.56, 0.04, 0.33],
      [0.24, 0.42, 0.2, 0.28],
    ];

    for (int i = 0; i < puffs.length; i++) {
      final p = puffs[i];
      final offset = Vec3(p[0] * sc + sway, p[1] * sc, p[2] * sc).rotateY(rotRad);
      _addVolumetricSphere(
        ops,
        trunkTop + offset,
        p[3] * sc,
        p[3] * sc * 0.84,
        size,
        i % 2 == 0 ? primaryLeaf : accentLeaf,
        weather,
      );
    }
  }

  void _emitVolumetricCypress(
    List<_DrawPrimitive> ops,
    Vec3 base,
    double sc,
    Size size,
    GardenWeather weather,
  ) {
    _emitCurvedStem(
      ops,
      base,
      base + Vec3(0, 0.45 * sc, 0),
      8.0 * sc,
      5.0 * sc,
      const Color(0xFF5C4033),
      size,
    );
    for (int tier = 0; tier < 4; tier++) {
      final y = base.y + (0.34 + tier * 0.24) * sc;
      final r = (0.42 - tier * 0.082) * sc;
      _addVolumetricSphere(
        ops,
        Vec3(base.x, y, base.z),
        r,
        r * 0.92,
        size,
        tier % 2 == 0 ? const Color(0xFF15803D) : const Color(0xFF16A34A),
        weather,
      );
    }
  }

  void _buildLavender3D(
    List<_DrawPrimitive> ops,
    Vec3 base,
    double sc,
    double rotRad,
    double sway,
    GardenPlant plant,
    Size size,
    GardenWeather weather,
  ) {
    final wilt = _plantWiltAmount(plant);
    final severeWither = _plantSevereWither(plant);
    // Silver-sage cushion leaves + arching aromatic flower spikes
    _emitBushCluster(
      ops,
      base + const Vec3(0, 0.03, 0),
      0.34 * sc * (1.0 - severeWither * 0.14),
      size,
      weather,
      leafBase: _adaptLeafColor(const Color(0xFF4D7C5D), wilt,
          severeWither: severeWither, seed: plant.id),
    );

    final lavHint = '${plant.name} ${plant.variety}'.toLowerCase();
    final spikeBaseCol = lavHint.contains('silver')
        ? const Color(0xFFC4B5FD)
        : (lavHint.contains('wild')
            ? const Color(0xFF6D28D9)
            : const Color(0xFF8B5CF6));
    final spikeCol = _adaptFlowerColor(spikeBaseCol, wilt,
        severeWither: severeWither, seed: plant.id);
    final stemCol = _adaptLeafColor(const Color(0xFF228B4E), wilt,
        severeWither: severeWither, seed: plant.id);
    const angles = [0.0, 1.0, 2.0, 3.1, 4.1, 5.2, 2.5];
    for (int i = 0; i < angles.length; i++) {
      final a = angles[i] + rotRad;
      final spread = (0.26 + wilt * 0.16 + severeWither * 0.14) * sc;
      final tipY = ((0.58 + (i % 2) * 0.14) - wilt * 0.32 - severeWither * 0.16) * sc;
      final tip = base + Vec3(cos(a) * spread + sway, tipY, sin(a) * spread);
      _emitCurvedStem(
        ops,
        base + const Vec3(0, 0.06, 0),
        tip,
        2.4 * sc,
        1.2 * sc,
        stemCol,
        size,
      );
      if (plant.growthStage >= 2) {
        final whorlCount = plant.growthStage == 3 ? 3 : 1;
        for (int w = 0; w < whorlCount; w++) {
          final pos = Vec3.lerp(base + Vec3(0, (0.28 - wilt * 0.08) * sc, 0), tip, 0.52 + w * 0.24);
          _addVolumetricSphere(
            ops,
            pos,
            (0.08 - w * 0.012) * sc * (1.0 - wilt * 0.18),
            0.095 * sc * (1.0 - wilt * 0.14),
            size,
            spikeCol,
            weather,
          );
        }
      }
    }
  }

  void _buildFlower3D(
    List<_DrawPrimitive> ops,
    Vec3 base,
    double sc,
    double rotRad,
    double sway,
    GardenPlant plant,
    Size size,
    GardenWeather weather,
  ) {
    final wilt = _plantWiltAmount(plant);
    final severeWither = _plantSevereWither(plant);
    final varName = '${plant.name} ${plant.variety}'.toLowerCase();
    final Color petalBaseColor = varName.contains('daisy')
        ? const Color(0xFFFAF5FF)
        : (varName.contains('peony')
            ? const Color(0xFFF472B6)
            : const Color(0xFFF9A8D4));
    final petalColor = _adaptFlowerColor(petalBaseColor, wilt,
        severeWither: severeWither, seed: plant.id);

    _emitBushCluster(
      ops,
      base,
      0.32 * sc * (1.0 - severeWither * 0.14),
      size,
      weather,
      leafBase: _adaptLeafColor(const Color(0xFF15803D), wilt,
          severeWither: severeWither, seed: plant.id),
    );

    final stems = plant.growthStage == 3 ? 3 : 2;
    for (int s = 0; s < stems; s++) {
      final a = rotRad + s * 2.1;
      final outRadius = (0.16 + wilt * 0.15 + severeWither * 0.12) * sc;
      final off = Vec3(cos(a) * outRadius, 0, sin(a) * outRadius);
      final tipY = ((0.48 + (s % 2) * 0.12) - wilt * 0.28 - severeWither * 0.14) * sc;
      final tip = base + off + Vec3(sway * (0.8 + s * 0.2), tipY, 0);
      _emitCurvedStem(
        ops,
        base + const Vec3(0, 0.05, 0),
        tip,
        2.8 * sc,
        1.5 * sc,
        _adaptLeafColor(const Color(0xFF15803D), wilt,
            severeWither: severeWither, seed: plant.id),
        size,
      );
      if (plant.growthStage == 3) {
        // Multi-petal cupped 3D blossom head that closes & droops strongly as wilt increases
        final openRadius = 0.09 * sc * (1.0 - wilt * 0.68 - severeWither * 0.22);
        final headDropY = (0.01 - wilt * 0.09 - severeWither * 0.07) * sc;
        for (int p = 0; p < 5; p++) {
          final pa = (p / 5.0) * 2 * pi + rotRad;
          _addVolumetricSphere(
            ops,
            tip + Vec3(cos(pa) * openRadius, headDropY, sin(pa) * openRadius),
            0.08 * sc * (1.0 - wilt * 0.25),
            0.068 * sc * (1.0 - wilt * 0.15),
            size,
            petalColor,
            weather,
          );
        }
        _addVolumetricSphere(
          ops,
          tip + Vec3(0, (0.02 - wilt * 0.035) * sc, 0),
          0.065 * sc * (1.0 - wilt * 0.2),
          0.055 * sc * (1.0 - wilt * 0.2),
          size,
          _adaptFlowerColor(const Color(0xFFFACC15), wilt),
          weather,
        );
      } else {
        _addVolumetricSphere(
          ops,
          tip + Vec3(0, -wilt * 0.03 * sc, 0),
          0.075 * sc * (1.0 - wilt * 0.18),
          0.085 * sc * (1.0 - wilt * 0.12),
          size,
          petalColor,
          weather,
        );
      }
    }
  }

  void _buildSunflower3D(
    List<_DrawPrimitive> ops,
    Vec3 base,
    double sc,
    double rotRad,
    double sway,
    GardenPlant plant,
    Size size,
    GardenWeather weather,
  ) {
    final wilt = _plantWiltAmount(plant);
    final severeWither = _plantSevereWither(plant);
    final varName = '${plant.name} ${plant.variety}'.toLowerCase();
    final Color petalBaseCol = varName.contains('marigold')
        ? const Color(0xFFFB923C)
        : (varName.contains('zinnia')
            ? const Color(0xFFF43F5E)
            : const Color(0xFFFACC15));
    final petalCol = _adaptFlowerColor(petalBaseCol, wilt,
        severeWither: severeWither, seed: plant.id);

    final tip = base +
        Vec3(
          sway * 0.6 + (wilt * 0.24 + severeWither * 0.18) * sc,
          (0.85 - wilt * 0.44 - severeWither * 0.20) * sc,
          (wilt * 0.18 + severeWither * 0.12) * sc,
        );
    _emitCurvedStem(
      ops,
      base + const Vec3(0, 0.03, 0),
      tip,
      4.8 * sc,
      2.8 * sc,
      _adaptLeafColor(const Color(0xFF16A34A), wilt,
          severeWither: severeWither, seed: plant.id),
      size,
    );
    // Broad leaves along stem (droop downward & turn olive-brown as wilt rises)
    for (int l = 0; l < 2; l++) {
      final lPos = Vec3.lerp(base, tip, 0.38 + l * 0.24) +
          Vec3((l == 0 ? -0.15 : 0.15) * sc,
                  (-wilt * 0.11 - severeWither * 0.10) * sc, 0)
              .rotateY(rotRad);
      _addVolumetricSphere(
        ops,
        lPos,
        0.14 * sc * (1.0 - severeWither * 0.24),
        0.07 * sc * (1.0 - severeWither * 0.18),
        size,
        _adaptLeafColor(const Color(0xFF22C55E), wilt,
            severeWither: severeWither, seed: plant.id),
        weather,
      );
    }

    if (plant.growthStage == 3) {
      const petals = 10;
      final openRadius = 0.16 * sc * (1.0 - wilt * 0.65 - severeWither * 0.24);
      for (int p = 0; p < petals; p++) {
        final a = (p / petals) * 2 * pi;
        final offset = Vec3(
          cos(a) * openRadius,
          sin(a) * openRadius - (wilt * 0.11 + severeWither * 0.09) * sc,
          (0.04 + wilt * 0.04) * sc,
        ).rotateY(rotRad);
        _addVolumetricSphere(
          ops,
          tip + offset,
          0.08 * sc * (1.0 - wilt * 0.22 - severeWither * 0.25),
          0.075 * sc * (1.0 - wilt * 0.16 - severeWither * 0.18),
          size,
          petalCol,
          weather,
        );
      }
      _addVolumetricSphere(
        ops,
        tip +
            Vec3(0, (-wilt * 0.05 - severeWither * 0.06) * sc,
                    (0.07 + wilt * 0.02) * sc)
                .rotateY(rotRad),
        0.125 * sc * (1.0 - wilt * 0.1 - severeWither * 0.12),
        0.12 * sc * (1.0 - wilt * 0.1 - severeWither * 0.12),
        size,
        Color.lerp(const Color(0xFF5C3A21), const Color(0xFF3B291D), severeWither)!,
        weather,
      );
    } else {
      _addVolumetricSphere(
        ops,
        tip + Vec3(0, -wilt * 0.04 * sc, 0),
        0.12 * sc * (1.0 - wilt * 0.18),
        0.12 * sc * (1.0 - wilt * 0.18),
        size,
        petalCol,
        weather,
      );
    }
  }

  void _buildSucculent3D(
    List<_DrawPrimitive> ops,
    Vec3 base,
    double sc,
    double rotRad,
    GardenPlant plant,
    Size size,
    GardenWeather weather,
  ) {
    final varName = '${plant.name} ${plant.variety}'.toLowerCase();
    final Color outerLeaf = varName.contains('moon')
        ? const Color(0xFF5EEAD4)
        : const Color(0xFF10B981);
    final Color innerLeaf = varName.contains('moon')
        ? const Color(0xFF99F6E4)
        : const Color(0xFF34D399);

    for (int ring = 0; ring < 2; ring++) {
      final count = ring == 0 ? 7 : 5;
      final rad = (ring == 0 ? 0.24 : 0.13) * sc;
      final lift = (ring == 0 ? 0.11 : 0.2) * sc;
      for (int i = 0; i < count; i++) {
        final a = (i / count) * 2 * pi + ring * 0.4 + rotRad;
        _addVolumetricSphere(
          ops,
          base + Vec3(cos(a) * rad, lift, sin(a) * rad),
          (ring == 0 ? 0.12 : 0.095) * sc,
          (ring == 0 ? 0.085 : 0.08) * sc,
          size,
          ring == 0 ? outerLeaf : innerLeaf,
          weather,
        );
      }
    }
    _addVolumetricSphere(
      ops,
      base + Vec3(0, 0.25 * sc, 0),
      0.085 * sc,
      0.08 * sc,
      size,
      const Color(0xFF6EE7B7),
      weather,
    );
  }

  void _buildDecoration3D(
    List<_DrawPrimitive> ops,
    GardenDecoration decor,
    Size size,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    final base = GardenCamera3D.gardenPercentToWorld(decor.x, decor.y);
    final rotRad = decor.rotation * pi / 180.0;
    final sc = decor.scale;

    final cProj = camera.project(base + Vec3(0, 0.35 * sc, 0), size);
    final bProj = camera.project(base, size);
    if (cProj != null) {
      hitTargetsOut.add(ProjectedHitTarget(
        center: cProj.offset,
        radius: (0.48 * sc * cProj.scale).clamp(24.0, 62.0),
        depth: cProj.depth,
        kind: 'decor',
        id: decor.id,
      ));
    }
    if (bProj != null) {
      ops.add(_GroundShadowOp(
        center: bProj.offset,
        rx: 0.48 * sc * bProj.scale,
        ry: 0.26 * sc * bProj.scale,
        depth: bProj.depth + 0.03,
        opacity: 0.28,
      ));
    }

    switch (decor.type) {
      case DecorationType.lantern:
        // Stone Toro Lantern + Glowing Warm Paper Firebox
        _addOctagonFlatDisc(ops, base + const Vec3(0, 0.03, 0), 0.22 * sc,
            0.22 * sc, 0.05 * sc, rotRad, const Color(0xFF9CA3AF), size, weather, sunDir);
        _emitCurvedStem(ops, base, base + Vec3(0, 0.42 * sc, 0), 9.0 * sc,
            7.0 * sc, const Color(0xFF9CA3AF), size);
        final firePos = base + Vec3(0, 0.56 * sc, 0);
        final fireProj = camera.project(firePos, size);
        if (fireProj != null) {
          ops.add(_GlowOrbOp(
            center: fireProj.offset,
            radius: (weather == GardenWeather.evening ? 0.9 : 0.45) *
                sc *
                fireProj.scale,
            depth: fireProj.depth - 0.02,
            color: const Color(0xFFFBBF24).withOpacity(
                weather == GardenWeather.evening ? 0.65 : 0.3),
          ));
        }
        _addVolumetricSphere(ops, firePos, 0.14 * sc, 0.14 * sc, size,
            const Color(0xFFFDE047), weather);
        _addOctagonFlatDisc(
          ops,
          base + Vec3(0, 0.72 * sc, 0),
          0.3 * sc,
          0.3 * sc,
          0.07 * sc,
          rotRad,
          const Color(0xFF6B7280),
          size,
          weather,
          sunDir,
        );
        break;

      case DecorationType.bench:
        // Warm Cedar Slatted Garden Bench with Iron Armrests (Rotates cleanly!)
        final leftFoot = base + Vec3(-0.34 * sc, 0, 0).rotateY(rotRad);
        final rightFoot = base + Vec3(0.34 * sc, 0, 0).rotateY(rotRad);
        _emitCurvedStem(ops, leftFoot, leftFoot + Vec3(0, 0.28 * sc, 0),
            4.5 * sc, 4.5 * sc, const Color(0xFF334155), size);
        _emitCurvedStem(ops, rightFoot, rightFoot + Vec3(0, 0.28 * sc, 0),
            4.5 * sc, 4.5 * sc, const Color(0xFF334155), size);

        // Seat planks + Backrest bar oriented by rotRad
        _emitTransformedBox(
          ops,
          base + Vec3(0, 0.26 * sc, 0.04 * sc).rotateY(rotRad),
          Vec3(0.84 * sc, 0.06 * sc, 0.34 * sc),
          rotRad,
          const Color(0xFFB45309),
          size,
          weather,
          sunDir,
        );
        _emitTransformedBox(
          ops,
          base + Vec3(0, 0.48 * sc, -0.14 * sc).rotateY(rotRad),
          Vec3(0.84 * sc, 0.24 * sc, 0.06 * sc),
          rotRad,
          const Color(0xFF92400E),
          size,
          weather,
          sunDir,
        );
        break;

      case DecorationType.stone:
        // Stacked Organic Zen River Cairn on raked sand ring
        _addOctagonFlatDisc(ops, base + const Vec3(0, 0.015, 0), 0.36 * sc,
            0.34 * sc, 0.02, rotRad, const Color(0xFFE7E5E4), size, weather, sunDir);
        _addVolumetricSphere(ops, base + Vec3(0, 0.13 * sc, 0), 0.22 * sc,
            0.13 * sc, size, const Color(0xFF64748B), weather);
        _addVolumetricSphere(ops, base + Vec3(0.02 * sc, 0.29 * sc, 0).rotateY(rotRad),
            0.15 * sc, 0.1 * sc, size, const Color(0xFF94A3B8), weather);
        _addVolumetricSphere(ops, base + Vec3(-0.01 * sc, 0.41 * sc, 0).rotateY(rotRad),
            0.095 * sc, 0.075 * sc, size, const Color(0xFFCBD5E1), weather);
        break;

      case DecorationType.birdbath:
        _emitCurvedStem(ops, base, base + Vec3(0, 0.48 * sc, 0), 8.0 * sc,
            6.0 * sc, const Color(0xFFD6D3D1), size);
        _addVolumetricSphere(ops, base + Vec3(0, 0.54 * sc, 0), 0.32 * sc,
            0.12 * sc, size, const Color(0xFFE7E5E4), weather);
        _addVolumetricSphere(ops, base + Vec3(0, 0.58 * sc, 0), 0.23 * sc,
            0.06 * sc, size, const Color(0xFF38BDF8), weather);
        break;

      case DecorationType.fountain:
        _addOctagonFlatDisc(ops, base + const Vec3(0, 0.04, 0), 0.42 * sc,
            0.42 * sc, 0.08 * sc, rotRad, const Color(0xFFCBD5E1), size, weather, sunDir);
        _addOctagonFlatDisc(ops, base + Vec3(0, 0.11 * sc, 0), 0.34 * sc,
            0.34 * sc, 0.02 * sc, rotRad, const Color(0xFF38BDF8), size, weather, sunDir);
        _emitCurvedStem(ops, base + Vec3(0, 0.1 * sc, 0),
            base + Vec3(0, 0.52 * sc, 0), 9.0 * sc, 6.0 * sc, const Color(0xFFE2E8F0), size);
        _addVolumetricSphere(ops, base + Vec3(0, 0.48 * sc, 0), 0.25 * sc,
            0.08 * sc, size, const Color(0xFFCBD5E1), weather);
        for (int s = 0; s < 4; s++) {
          final a = (s / 4.0) * 2 * pi + rotRad + timeSeconds * 2.2;
          _emitCurvedStem(
            ops,
            base + Vec3(0, 0.58 * sc, 0),
            base + Vec3(cos(a) * 0.22 * sc, 0.22 * sc, sin(a) * 0.22 * sc),
            2.2,
            1.2,
            const Color(0xFF7DD3FC),
            size,
          );
        }
        break;

      case DecorationType.windchime:
        _emitCurvedStem(ops, base + Vec3(-0.18 * sc, 0, 0).rotateY(rotRad),
            base + Vec3(-0.18 * sc, 0.8 * sc, 0).rotateY(rotRad), 4.0 * sc, 3.2 * sc,
            const Color(0xFF78350F), size);
        _emitCurvedStem(ops, base + Vec3(0.18 * sc, 0, 0).rotateY(rotRad),
            base + Vec3(0.18 * sc, 0.8 * sc, 0).rotateY(rotRad), 4.0 * sc, 3.2 * sc,
            const Color(0xFF78350F), size);
        _emitCurvedStem(ops, base + Vec3(-0.22 * sc, 0.78 * sc, 0).rotateY(rotRad),
            base + Vec3(0.22 * sc, 0.78 * sc, 0).rotateY(rotRad), 4.2 * sc, 4.2 * sc,
            const Color(0xFF92400E), size);
        for (int t = -1; t <= 1; t++) {
          final sway = sin(timeSeconds * 3.0 + t) * 0.04;
          final top = base + Vec3(t * 0.08 * sc, 0.76 * sc, 0).rotateY(rotRad);
          _emitCurvedStem(ops, top, top + Vec3(sway, -0.24 * sc, 0), 2.5 * sc,
              2.5 * sc, const Color(0xFFFDE68A), size);
        }
        break;

      case DecorationType.shrub:
        _emitBushCluster(
          ops,
          base,
          0.55 * sc,
          size,
          weather,
          blossomTint: const Color(0xFF93C5FD),
        );
        break;

      case DecorationType.archway:
        final lPillar = base + Vec3(-0.42 * sc, 0, 0).rotateY(rotRad);
        final rPillar = base + Vec3(0.42 * sc, 0, 0).rotateY(rotRad);
        _emitCurvedStem(ops, lPillar, lPillar + Vec3(0, 1.05 * sc, 0), 6.5 * sc,
            5.5 * sc, const Color(0xFF78350F), size);
        _emitCurvedStem(ops, rPillar, rPillar + Vec3(0, 1.05 * sc, 0), 6.5 * sc,
            5.5 * sc, const Color(0xFF78350F), size);
        _emitCurvedStem(
          ops,
          lPillar + Vec3(0, 1.02 * sc, 0),
          rPillar + Vec3(0, 1.02 * sc, 0),
          7.0 * sc,
          7.0 * sc,
          const Color(0xFF92400E),
          size,
          midBend: Vec3(0, 0.24 * sc, 0),
        );
        // Climbing Blossom Vines crowning the archway
        for (int v = -2; v <= 2; v++) {
          final vp = base +
              Vec3(v * 0.19 * sc, (1.08 + (2 - v.abs()) * 0.06) * sc, 0)
                  .rotateY(rotRad);
          _addVolumetricSphere(ops, vp, 0.14 * sc, 0.11 * sc, size,
              const Color(0xFF22C55E), weather);
          if (v.abs() <= 1) {
            _addVolumetricSphere(ops, vp + Vec3(0, 0.05 * sc, 0.04 * sc),
                0.08 * sc, 0.075 * sc, size, const Color(0xFFF9A8D4), weather);
          }
        }
        break;
    }
  }

  void _emitBushCluster(
    List<_DrawPrimitive> ops,
    Vec3 base,
    double sc,
    Size size,
    GardenWeather weather, {
    Color leafBase = const Color(0xFF22C55E),
    Color? blossomTint,
  }) {
    final offsets = <List<double>>[
      [0.0, 0.24, 0.0, 0.34],
      [-0.24, 0.16, 0.12, 0.26],
      [0.24, 0.16, -0.08, 0.26],
      [0.06, 0.18, 0.22, 0.24],
    ];
    for (int i = 0; i < offsets.length; i++) {
      final p = offsets[i];
      _addVolumetricSphere(
        ops,
        base + Vec3(p[0] * sc, p[1] * sc, p[2] * sc),
        p[3] * sc,
        p[3] * sc * 0.85,
        size,
        leafBase,
        weather,
      );
    }
    if (blossomTint != null) {
      for (int i = 0; i < 4; i++) {
        final a = i * 1.55;
        _addVolumetricSphere(
          ops,
          base + Vec3(cos(a) * 0.18 * sc, 0.3 * sc, sin(a) * 0.16 * sc),
          0.085 * sc,
          0.08 * sc,
          size,
          blossomTint,
          weather,
        );
      }
    }
  }

  void _buildWildlife(List<_DrawPrimitive> ops, Size size, GardenWeather w) {
    if (gardenState.showButterflies && w != GardenWeather.rainy) {
      final bt = timeSeconds * (butterflyActive ? 2.1 : 1.0);
      final bx = -0.7 + cos(bt) * 1.65;
      final bz = -0.3 + sin(bt * 1.4) * 1.25;
      final by = GardenTerrainMath.heightAt(bx, bz) + 0.85 + 0.16 * sin(bt * 3.0);
      final bp = camera.project(Vec3(bx, by, bz), size);
      if (bp != null) {
        hitTargetsOut.add(ProjectedHitTarget(
          center: bp.offset,
          radius: 22,
          depth: bp.depth,
          kind: 'butterfly',
        ));
        final flap = 0.7 + 0.3 * sin(timeSeconds * 16.0);
        ops.add(_ShadedSphereOp(
          center: bp.offset + const Offset(-4, 0),
          rx: 5.5 * flap,
          ry: 4.5,
          depth: bp.depth - 0.04,
          highlightColor: const Color(0xFFFDE68A),
          midColor: const Color(0xFFF472B6),
          shadowColor: const Color(0xFFDB2777),
        ));
        ops.add(_ShadedSphereOp(
          center: bp.offset + const Offset(4, 0),
          rx: 5.5 * flap,
          ry: 4.5,
          depth: bp.depth - 0.04,
          highlightColor: const Color(0xFFFDE68A),
          midColor: const Color(0xFFF472B6),
          shadowColor: const Color(0xFFDB2777),
        ));
      }
    }

    if (gardenState.showBirds) {
      final gt = timeSeconds * (birdActive ? 1.8 : 0.7);
      final bx = cos(gt) * 2.1;
      final bz = -1.6 + sin(gt) * 1.3;
      final by = 1.85 + sin(gt * 2.2) * 0.25;
      final bp = camera.project(Vec3(bx, by, bz), size);
      if (bp != null) {
        hitTargetsOut.add(ProjectedHitTarget(
          center: bp.offset,
          radius: 22,
          depth: bp.depth,
          kind: 'bird',
        ));
        ops.add(_ShadedSphereOp(
          center: bp.offset,
          rx: 5.5,
          ry: 4.2,
          depth: bp.depth,
          highlightColor: const Color(0xFFBAE6FD),
          midColor: const Color(0xFF0284C7),
          shadowColor: const Color(0xFF0369A1),
        ));
      }
    }

    if (gardenState.showRabbits) {
      final hop = rabbitActive
          ? (sin(timeSeconds * 8.0).abs() * 0.26)
          : (sin(timeSeconds * 2.2).abs() * 0.05);
      final rx = -2.2 + sin(timeSeconds * 0.35) * 0.35;
      const rz = 2.1;
      final ry = GardenTerrainMath.heightAt(rx, rz) + hop;
      final rProj = camera.project(Vec3(rx, ry + 0.14, rz), size);
      if (rProj != null) {
        hitTargetsOut.add(ProjectedHitTarget(
          center: rProj.offset,
          radius: 26,
          depth: rProj.depth,
          kind: 'rabbit',
        ));
      }
      _addVolumetricSphere(ops, Vec3(rx, ry + 0.14, rz), 0.15, 0.13, size,
          const Color(0xFFF5F5F4), w,
          castShadow: true);
      _addVolumetricSphere(ops, Vec3(rx + 0.08, ry + 0.27, rz + 0.04), 0.095,
          0.09, size, const Color(0xFFFAFAF9), w);
    }
  }

  void _buildWateringStream(
    List<_DrawPrimitive> ops,
    GardenPlant target,
    Size size,
  ) {
    final anchor = GardenCamera3D.gardenPercentToWorld(target.x, target.y);
    final spout = anchor + const Vec3(0.42, 1.15, 0.18);
    final spoutProj = camera.project(spout, size);
    if (spoutProj != null) {
      ops.add(_GlowOrbOp(
        center: spoutProj.offset,
        radius: 18,
        depth: spoutProj.depth - 0.1,
        color: const Color(0xFF38BDF8).withOpacity(0.55),
      ));
    }
    for (int d = 0; d < 7; d++) {
      final frac = ((wateringProgress * 1.4 + d * 0.14) % 1.0);
      final drop = Vec3(
        spout.x - frac * 0.42,
        spout.y - frac * frac * 0.95,
        spout.z - frac * 0.18,
      );
      final dp = camera.project(drop, size);
      if (dp != null) {
        ops.add(_ShadedSphereOp(
          center: dp.offset,
          rx: 4.5,
          ry: 6.5,
          depth: dp.depth - 0.12,
          highlightColor: Colors.white,
          midColor: const Color(0xFF7DD3FC),
          shadowColor: const Color(0xFF0284C7),
        ));
      }
    }
  }

  void _paintPendingPlacementPreview(
    Canvas canvas,
    GardenPendingPlacement pending,
    Size size,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    final previewOps = <_DrawPrimitive>[];
    final prevLen = hitTargetsOut.length;

    final now = DateTime.now();
    if (pending.entry.isPlant && pending.entry.plantType != null) {
      final previewPlant = GardenPlant(
        id: '__pending_preview__',
        type: pending.entry.plantType!,
        name: pending.entry.name,
        variety: pending.entry.variety,
        x: pending.x,
        y: pending.y,
        growthStage: 2,
        stageProgress: 60,
        waterCount: 0,
        plantedAt: now,
      );
      _buildPlant3D(previewOps, previewPlant, size, weather, sunDir);
    } else if (pending.entry.decorationType != null) {
      final previewDecor = GardenDecoration(
        id: '__pending_preview__',
        type: pending.entry.decorationType!,
        name: pending.entry.name,
        x: pending.x,
        y: pending.y,
        placedAt: now,
      );
      _buildDecoration3D(previewOps, previewDecor, size, weather, sunDir);
    }

    // Do not pollute interactive hitTargetsOut with preview geometry
    if (hitTargetsOut.length > prevLen) {
      hitTargetsOut.removeRange(prevLen, hitTargetsOut.length);
    }

    previewOps.sort((a, b) => b.depth.compareTo(a.depth));
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = const Color.fromRGBO(255, 255, 255, 0.78),
    );
    for (final op in previewOps) {
      op.draw(canvas);
    }
    canvas.restore();
  }

  void _paintSelectionAndEditGizmos(Canvas canvas, Size size) {
    // Show Pond Exclusion Halo if placing/dragging plants
    if (showPondExclusionHalo) {
      final pondProj = camera.project(const Vec3(2.15, 0.02, 1.95), size);
      if (pondProj != null) {
        canvas.drawOval(
          Rect.fromCenter(
            center: pondProj.offset,
            width: 2.85 * pondProj.scale,
            height: 1.45 * pondProj.scale,
          ),
          Paint()
            ..color = const Color(0xFF38BDF8).withOpacity(0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }
    }

    // Placement target cursor feedback & floating pending item identification pill
    final Offset? activePreviewPct =
        pendingPlacement != null ? Offset(pendingPlacement!.x, pendingPlacement!.y) : placementPreviewPercent;
    if (activePreviewPct != null) {
      final bool isPlantPlacement =
          pendingPlacement == null ? showPondExclusionHalo : pendingPlacement!.entry.isPlant;
      final bool insidePond = isPlantPlacement &&
          GardenTerrainMath.isInsidePondPercent(
            activePreviewPct.dx,
            activePreviewPct.dy,
          );
      final wPos = GardenCamera3D.gardenPercentToWorld(
        activePreviewPct.dx,
        activePreviewPct.dy,
      );
      final proj = camera.project(wPos + const Vec3(0, 0.04, 0), size);
      if (proj != null) {
        final col = insidePond ? const Color(0xFFF59E0B) : const Color(0xFF10B981);
        final pulse = 1.0 + 0.07 * sin(timeSeconds * 4.5);
        canvas.drawOval(
          Rect.fromCenter(
            center: proj.offset,
            width: (0.98 * pulse * proj.scale).clamp(28.0, 90.0),
            height: (0.56 * pulse * proj.scale).clamp(16.0, 52.0),
          ),
          Paint()
            ..color = col.withOpacity(0.18)
            ..style = PaintingStyle.fill,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: proj.offset,
            width: (0.98 * pulse * proj.scale).clamp(28.0, 90.0),
            height: (0.56 * pulse * proj.scale).clamp(16.0, 52.0),
          ),
          Paint()
            ..color = col.withOpacity(0.92)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6,
        );

        if (pendingPlacement != null) {
          final headY = pendingPlacement!.entry.plantType == PlantType.tree ? 1.15 : 0.72;
          final headProj =
              camera.project(wPos + Vec3(0, headY, 0), size) ?? proj;
          _drawFloatingLabelPill(
            canvas,
            size,
            headProj.offset,
            insidePond
                ? '⚠️ Move onto green meadow'
                : '📍 ${pendingPlacement!.entry.emoji} ${pendingPlacement!.entry.name}',
            accentColor: col,
            prominent: true,
          );
        }
      }
    }

    final occupiedLabelRects = <Rect>[];

    // Optional compact object legend labels across placed objects
    if (showObjectBadges) {
      final selectedId = selectedPlant?.id ?? selectedDecoration?.id;
      final labelItems =
          <({double depth, Offset head, String label, Color accent})>[];

      for (final plant in gardenState.plants) {
        if (plant.id == selectedId) continue;
        final idInfo = identifyPlant(plant);
        final w = GardenCamera3D.gardenPercentToWorld(plant.x, plant.y);
        final hOffset = plant.type == PlantType.tree && plant.growthStage >= 2
            ? 1.18 * plant.scale
            : (0.55 + plant.growthStage * 0.14) * plant.scale;
        final p = camera.project(w + Vec3(0, hOffset, 0), size);
        if (p != null) {
          labelItems.add((
            depth: p.depth,
            head: p.offset,
            label: '${idInfo.emoji} ${idInfo.displayName}',
            accent: Color(idInfo.accentColorValue),
          ));
        }
      }

      for (final decor in gardenState.decorations) {
        if (decor.id == selectedId) continue;
        final idInfo = identifyDecoration(decor);
        final w = GardenCamera3D.gardenPercentToWorld(decor.x, decor.y);
        final hOffset = (decor.type == DecorationType.archway ? 1.25 : 0.78) *
            decor.scale;
        final p = camera.project(w + Vec3(0, hOffset, 0), size);
        if (p != null) {
          labelItems.add((
            depth: p.depth,
            head: p.offset,
            label: '${idInfo.emoji} ${idInfo.displayName}',
            accent: Color(idInfo.accentColorValue),
          ));
        }
      }

      labelItems.sort((a, b) => a.depth.compareTo(b.depth));
      for (final item in labelItems) {
        _drawFloatingLabelPill(
          canvas,
          size,
          item.head,
          item.label,
          accentColor: item.accent,
          occupiedRects: occupiedLabelRects,
        );
      }
    }

    Vec3? selAnchor;
    double selRot = 0.0;
    double selScale = 1.0;
    double selHeadHeight = 0.85;
    String? selLabel;
    Color selAccent = const Color(0xFF38BDF8);

    if (selectedPlant != null) {
      final info = identifyPlant(selectedPlant!);
      selAnchor = GardenCamera3D.gardenPercentToWorld(
          selectedPlant!.x, selectedPlant!.y);
      selRot = selectedPlant!.rotation * pi / 180.0;
      selScale = selectedPlant!.scale;
      selHeadHeight = selectedPlant!.type == PlantType.tree &&
              selectedPlant!.growthStage >= 2
          ? 1.35 * selScale
          : (0.65 + selectedPlant!.growthStage * 0.15) * selScale;
      selLabel = '${info.emoji} ${info.displayName}';
      selAccent = Color(info.accentColorValue);
    } else if (selectedDecoration != null) {
      final info = identifyDecoration(selectedDecoration!);
      selAnchor = GardenCamera3D.gardenPercentToWorld(
          selectedDecoration!.x, selectedDecoration!.y);
      selRot = selectedDecoration!.rotation * pi / 180.0;
      selScale = selectedDecoration!.scale;
      selHeadHeight = (selectedDecoration!.type == DecorationType.archway
              ? 1.35
              : 0.9) *
          selScale;
      selLabel = '${info.emoji} ${info.displayName}';
      selAccent = Color(info.accentColorValue);
    }

    if (selAnchor != null) {
      final proj = camera.project(selAnchor + const Vec3(0, 0.04, 0), size);
      if (proj != null) {
        final pulse = 1.0 + 0.08 * sin(timeSeconds * 4.0);
        final rw = (1.12 * selScale * pulse * proj.scale).clamp(28.0, 104.0);
        final rh = rw * 0.56;
        final ringColor = isEditMode ? const Color(0xFFF59E0B) : selAccent;

        canvas.drawOval(
          Rect.fromCenter(center: proj.offset, width: rw * 1.25, height: rh * 1.25),
          Paint()
            ..color = ringColor.withOpacity(0.14)
            ..style = PaintingStyle.fill,
        );
        canvas.drawOval(
          Rect.fromCenter(center: proj.offset, width: rw, height: rh),
          Paint()
            ..color = ringColor.withOpacity(0.24)
            ..style = PaintingStyle.fill,
        );
        canvas.drawOval(
          Rect.fromCenter(center: proj.offset, width: rw, height: rh),
          Paint()
            ..color = ringColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = isEditMode ? 2.8 : 2.2,
        );

        // Orientation directional arrow in Edit Mode
        if (isEditMode) {
          final tipWorld =
              selAnchor + Vec3(0, 0.06, 0.65 * selScale).rotateY(selRot);
          final tipProj = camera.project(tipWorld, size);
          if (tipProj != null) {
            canvas.drawLine(
              proj.offset,
              tipProj.offset,
              Paint()
                ..color = const Color(0xFFF59E0B)
                ..strokeWidth = 2.6
                ..strokeCap = StrokeCap.round,
            );
            canvas.drawCircle(
              tipProj.offset,
              4.5,
              Paint()..color = const Color(0xFFF59E0B),
            );
          }
        }

        if (selLabel != null) {
          final headProj =
              camera.project(selAnchor + Vec3(0, selHeadHeight, 0), size) ??
                  proj;
          _drawFloatingLabelPill(
            canvas,
            size,
            headProj.offset,
            selLabel,
            accentColor: ringColor,
            prominent: true,
          );
        }
      }
    }
  }

  void _drawFloatingLabelPill(
    Canvas canvas,
    Size size,
    Offset headScreen,
    String text, {
    required Color accentColor,
    bool prominent = false,
    List<Rect>? occupiedRects,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white,
          fontSize: prominent ? 12.0 : 10.2,
          fontWeight: prominent ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: prominent ? 200 : 138);

    final padH = prominent ? 10.0 : 7.0;
    final padV = prominent ? 5.0 : 3.5;
    final pillW = tp.width + padH * 2;
    final pillH = tp.height + padV * 2;

    final double maxLeft = max<double>(8.0, size.width - pillW - 8.0);
    final double maxTop = max<double>(42.0, size.height - pillH - 12.0);
    final double clampedLeft =
        (headScreen.dx - pillW / 2).clamp(8.0, maxLeft).toDouble();
    final double clampedTop =
        (headScreen.dy - pillH - (prominent ? 14.0 : 6.0))
            .clamp(42.0, maxTop)
            .toDouble();

    Rect rawRect = Rect.fromLTWH(clampedLeft, clampedTop, pillW, pillH);
    if (occupiedRects != null) {
      for (final existing in occupiedRects) {
        if (existing.inflate(2.0).overlaps(rawRect)) {
          final double shiftedTop = (existing.top - pillH - 4.0)
              .clamp(42.0, maxTop)
              .toDouble();
          rawRect = Rect.fromLTWH(clampedLeft, shiftedTop, pillW, pillH);
          if (occupiedRects.any((e) => e.inflate(1.5).overlaps(rawRect))) {
            return; // skip crowded label instead of stacking text illegibly
          }
          break;
        }
      }
      occupiedRects.add(rawRect);
    }

    final rrect = RRect.fromRectAndRadius(
      rawRect,
      Radius.circular(prominent ? 12 : 9),
    );

    if (prominent) {
      final stemStart = Offset(rawRect.center.dx, rawRect.bottom);
      canvas.drawLine(
        stemStart,
        headScreen,
        Paint()
          ..color = accentColor.withOpacity(0.9)
          ..strokeWidth = 1.6,
      );
      canvas.drawCircle(headScreen, 3.0, Paint()..color = accentColor);
    }

    canvas.drawRRect(
      rrect.shift(const Offset(0, 2)),
      Paint()..color = Colors.black.withOpacity(0.28),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = prominent
            ? const Color(0xFF1E1B4B).withOpacity(0.92)
            : Colors.black.withOpacity(0.68),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = prominent
            ? accentColor.withOpacity(0.95)
            : Colors.white.withOpacity(0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = prominent ? 1.5 : 0.9,
    );

    tp.paint(canvas, Offset(rawRect.left + padH, rawRect.top + padV));
  }

  void _paintWeatherForeground(
    Canvas canvas,
    Size size,
    GardenWeather weather,
  ) {
    if (weather == GardenWeather.sunny) {
      final rayPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFEF08A).withOpacity(0.045),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size);
      final rayPath = Path()
        ..moveTo(0, 0)
        ..lineTo(size.width * 0.34, 0)
        ..lineTo(size.width * 0.72, size.height)
        ..lineTo(size.width * 0.22, size.height)
        ..close();
      canvas.drawPath(rayPath, rayPaint);
    } else if (weather == GardenWeather.rainy) {
      final rainPaint = Paint()
        ..color = const Color(0xFFE0F2FE).withOpacity(0.45)
        ..strokeWidth = 1.25
        ..strokeCap = StrokeCap.round;
      final drops = simplified3D ? 18 : 34;
      for (int i = 0; i < drops; i++) {
        final rx = ((i * 37.0 + timeSeconds * 36) % (size.width + 20)) - 10;
        final ry = ((i * 53.0 + timeSeconds * 270) % (size.height + 20)) - 10;
        canvas.drawLine(Offset(rx, ry), Offset(rx - 7, ry + 18), rainPaint);
      }
    } else if (weather == GardenWeather.evening) {
      // Drifting Firefly Golden Glow Orbs
      final count = simplified3D ? 4 : 8;
      for (int i = 0; i < count; i++) {
        final fx = size.width * (0.16 + 0.68 * (0.5 + 0.5 * sin(timeSeconds * 0.7 + i)));
        final fy = size.height * (0.42 + 0.34 * (0.5 + 0.5 * cos(timeSeconds * 0.9 + i * 1.4)));
        canvas.drawCircle(
          Offset(fx, fy),
          6.5,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFDE68A).withOpacity(0.8),
                Colors.transparent,
              ],
            ).createShader(Rect.fromCircle(center: Offset(fx, fy), radius: 6.5)),
        );
      }
    }
  }

  void _addVolumetricSphere(
    List<_DrawPrimitive> ops,
    Vec3 worldCenter,
    double rxWorld,
    double ryWorld,
    Size size,
    Color baseColor,
    GardenWeather weather, {
    bool castShadow = false,
  }) {
    final proj = camera.project(worldCenter, size);
    if (proj == null) return;

    final hsl = HSLColor.fromColor(baseColor);
    final isEvening = weather == GardenWeather.evening;
    final highlight = hsl
        .withLightness(min(0.92, hsl.lightness + (isEvening ? 0.08 : 0.2)))
        .toColor();
    final mid =
        hsl.withLightness((hsl.lightness - (isEvening ? 0.14 : 0.0)).clamp(0.1, 0.9)).toColor();
    final shadow = hsl
        .withLightness(max(0.08, hsl.lightness - (isEvening ? 0.32 : 0.24)))
        .toColor();

    ops.add(_ShadedSphereOp(
      center: proj.offset,
      rx: rxWorld * proj.scale,
      ry: ryWorld * proj.scale,
      depth: proj.depth,
      highlightColor: highlight,
      midColor: mid,
      shadowColor: shadow,
    ));

    if (castShadow) {
      final ground = Vec3(
        worldCenter.x,
        GardenTerrainMath.heightAt(worldCenter.x, worldCenter.z),
        worldCenter.z,
      );
      final gp = camera.project(ground, size);
      if (gp != null) {
        ops.add(_GroundShadowOp(
          center: gp.offset,
          rx: rxWorld * gp.scale * 0.95,
          ry: rxWorld * gp.scale * 0.5,
          depth: gp.depth + 0.025,
          opacity: 0.24,
        ));
      }
    }
  }

  void _emitCurvedStem(
    List<_DrawPrimitive> ops,
    Vec3 a,
    Vec3 b,
    double startW,
    double endW,
    Color color,
    Size size, {
    Vec3? midBend,
  }) {
    final mid = Vec3.lerp(a, b, 0.5) + (midBend ?? Vec3.lerp(const Vec3(0, 0, 0), b - a, 0.08));
    final pa = camera.project(a, size);
    final pm = camera.project(mid, size);
    final pb = camera.project(b, size);
    if (pa == null || pm == null || pb == null) return;

    ops.add(_TaperedStemOp(
      pts: [pa.offset, pm.offset, pb.offset],
      startWidth: max(1.2, startW * (pa.scale / 55.0)),
      endWidth: max(1.0, endW * (pb.scale / 55.0)),
      depth: (pa.depth + pm.depth + pb.depth) / 3.0,
      color: color,
    ));
  }

  void _emitTransformedBox(
    List<_DrawPrimitive> ops,
    Vec3 center,
    Vec3 dim,
    double rotRad,
    Color color,
    Size size,
    GardenWeather weather,
    Vec3 sunDir,
  ) {
    final hx = dim.x * 0.5;
    final hy = dim.y * 0.5;
    final hz = dim.z * 0.5;
    Vec3 p(double sx, double sy, double sz) =>
        center + Vec3(sx * hx, sy * hy, sz * hz).rotateY(rotRad);

    final faces = <List<Vec3>>[
      [p(-1, 1, -1), p(1, 1, -1), p(1, 1, 1), p(-1, 1, 1)], // top
      [p(-1, -1, 1), p(1, -1, 1), p(1, 1, 1), p(-1, 1, 1)], // front
      [p(1, -1, -1), p(-1, -1, -1), p(-1, 1, -1), p(1, 1, -1)], // back
      [p(-1, -1, -1), p(-1, -1, 1), p(-1, 1, 1), p(-1, 1, -1)], // left
      [p(1, -1, 1), p(1, -1, -1), p(1, 1, -1), p(1, 1, 1)], // right
    ];

    for (final f in faces) {
      final pts = <Offset>[];
      double dSum = 0;
      for (final v in f) {
        final proj = camera.project(v, size);
        if (proj == null) return;
        pts.add(proj.offset);
        dSum += proj.depth;
      }
      final n = (f[1] - f[0]).cross(f[2] - f[0]).normalized();
      ops.add(_PolyDrawOp(
        pts: pts,
        depth: dSum / 4.0,
        fill: _lit(color, n, sunDir, weather, dSum / 4.0),
      ));
    }
  }

  @override
  bool shouldRepaint(covariant Garden3DRenderer oldDelegate) => true;
}
