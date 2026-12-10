import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/garden_models.dart';
import 'garden_3d_renderer.dart';
import 'garden_webgl_controller.dart';
import 'garden_webgl_view.dart';

class Garden3DSceneWidget extends StatefulWidget {
  final DigitalGardenState gardenState;
  final GardenPlant? selectedPlant;
  final GardenDecoration? selectedDecoration;
  final String? activePlacementType;
  final GardenPendingPlacement? pendingPlacement;
  final Function(double x, double y)? onUpdatePendingPlacement;
  final Offset? focusTargetPercent;
  final int focusRequestTick;
  final bool showObjectBadges;
  final VoidCallback? onToggleObjectBadges;
  final String? wateringPlantId;
  final int richnessLevel;
  final bool isEditMode;
  final bool isMoveToolActive;
  final bool simplified3D;
  final Function(GardenPlant) onSelectPlant;
  final Function(GardenDecoration) onSelectDecoration;
  final Function(double x, double y) onPlaceObject;
  final Function(String kind, String id, double x, double y)? onMoveObject;
  final Function(String kind, String id)? onMoveEnd;
  final ValueChanged<bool>? onViewportTouchChanged;
  final VoidCallback? onClearSelection;
  final VoidCallback? onBackgroundTap;

  const Garden3DSceneWidget({
    super.key,
    required this.gardenState,
    this.selectedPlant,
    this.selectedDecoration,
    this.activePlacementType,
    this.pendingPlacement,
    this.onUpdatePendingPlacement,
    this.focusTargetPercent,
    this.focusRequestTick = 0,
    this.showObjectBadges = false,
    this.onToggleObjectBadges,
    this.wateringPlantId,
    this.richnessLevel = 2,
    this.isEditMode = false,
    this.isMoveToolActive = false,
    this.simplified3D = false,
    required this.onSelectPlant,
    required this.onSelectDecoration,
    required this.onPlaceObject,
    this.onMoveObject,
    this.onMoveEnd,
    this.onViewportTouchChanged,
    this.onClearSelection,
    this.onBackgroundTap,
  });

  @override
  State<Garden3DSceneWidget> createState() => _Garden3DSceneWidgetState();
}

class _Garden3DSceneWidgetState extends State<Garden3DSceneWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _loopController;
  final DateTime _mountTime = DateTime.now();
  final GardenWebGLController _webGLController = GardenWebGLController();
  GardenCamera3D _camera = const GardenCamera3D();
  Vec3? _zoomFocusTarget;
  final List<ProjectedHitTarget> _hitTargets = [];

  double _startScaleDistance = 10.2;
  double _lastScaleRotation = 0.0;
  Offset? _lastFocalPoint;
  Size? _lastSize;
  int _activePointers = 0;
  bool _wasMultiTouch = false;

  String? _draggingKind;
  String? _draggingId;
  bool _draggingPendingPlacement = false;
  Offset? _placementPreviewPercent;

  bool _butterflyActive = false;
  bool _birdActive = false;
  bool _rabbitActive = false;
  bool _koiActive = false;
  double _wateringAnimProgress = 0.0;
  double _displayedVitality = 1.0;
  double _fromVitality = 1.0;
  double _targetVitality = 1.0;
  DateTime? _vitalityTransitionStart;

  @override
  void initState() {
    super.initState();
    _displayedVitality = widget.gardenState.flowerVitality.clamp(0.0, 1.0);
    _fromVitality = _displayedVitality;
    _targetVitality = _displayedVitality;
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant Garden3DSceneWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextVitality = widget.gardenState.flowerVitality.clamp(0.0, 1.0);
    if ((nextVitality - _targetVitality).abs() > 0.001) {
      _fromVitality = _displayedVitality;
      _targetVitality = nextVitality;
      _vitalityTransitionStart = DateTime.now();
    }
    if (widget.wateringPlantId != null &&
        oldWidget.wateringPlantId != widget.wateringPlantId) {
      _wateringAnimProgress = 0.0;
    }
    if (widget.activePlacementType == null &&
        widget.pendingPlacement == null &&
        _draggingId == null &&
        _placementPreviewPercent != null) {
      _placementPreviewPercent = null;
    }
    if (widget.pendingPlacement == null) {
      _draggingPendingPlacement = false;
    }
    if (widget.focusRequestTick != oldWidget.focusRequestTick &&
        widget.focusTargetPercent != null) {
      if (GardenWebGLView.isSupported) {
        _webGLController.focus(
          widget.focusTargetPercent!.dx,
          widget.focusTargetPercent!.dy,
        );
      } else {
        final world = GardenCamera3D.gardenPercentToWorld(
          widget.focusTargetPercent!.dx,
          widget.focusTargetPercent!.dy,
        );
        _camera = _camera.copyWith(
          target: Vec3.lerp(
            const Vec3(0, 0.35, -0.1),
            Vec3(world.x, world.y + 0.35, world.z),
            0.72,
          ),
          distance: min(_camera.distance, 8.6),
        );
      }
    }

    if (GardenWebGLView.isSupported) {
      _webGLController.sendState(_buildWebGLStatePayload());
    }
  }

  Map<String, dynamic> _buildWebGLStatePayload() {
    return {
      'weather': widget.gardenState.weather.name,
      'wellbeingState': widget.gardenState.wellbeingState.name,
      'flowerVitality': widget.gardenState.flowerVitality.clamp(0.0, 1.0),
      'plants': widget.gardenState.plants.map((p) {
        final idInfo = identifyPlant(p);
        return {
          ...p.toMap(),
          'emoji': idInfo.emoji,
          'name': idInfo.displayName,
        };
      }).toList(),
      'decorations': widget.gardenState.decorations.map((d) {
        final idInfo = identifyDecoration(d);
        return {
          ...d.toMap(),
          'emoji': idInfo.emoji,
          'name': idInfo.displayName,
        };
      }).toList(),
      'selectedId': widget.selectedPlant?.id ?? widget.selectedDecoration?.id,
      'isEditMode': widget.isEditMode,
      'isMoveToolActive': widget.isMoveToolActive,
      'wateringPlantId': widget.wateringPlantId,
      'showLabels': widget.showObjectBadges,
      'richnessLevel': widget.richnessLevel,
      'pendingPlacement': widget.pendingPlacement == null
          ? null
          : {
              'x': widget.pendingPlacement!.x,
              'y': widget.pendingPlacement!.y,
              'entry': {
                'isPlant': widget.pendingPlacement!.entry.isPlant,
                'plantType': widget.pendingPlacement!.entry.plantType?.name,
                'decorationType':
                    widget.pendingPlacement!.entry.decorationType?.name,
                'variety': widget.pendingPlacement!.entry.variety,
                'name': widget.pendingPlacement!.entry.name,
                'emoji': widget.pendingPlacement!.entry.emoji,
              },
            },
    };
  }

  void _handleWebGLEvent(Map<String, dynamic> event) {
    final type = event['type']?.toString();
    if (type == 'select') {
      final kind = event['kind']?.toString();
      final id = event['id']?.toString();
      if (kind == 'plant' && id != null) {
        final found = widget.gardenState.plants.where((p) => p.id == id).toList();
        if (found.isNotEmpty) widget.onSelectPlant(found.first);
      } else if (kind == 'decor' && id != null) {
        final found =
            widget.gardenState.decorations.where((d) => d.id == id).toList();
        if (found.isNotEmpty) widget.onSelectDecoration(found.first);
      }
    } else if (type == 'clearSelection') {
      widget.onClearSelection?.call();
    } else if (type == 'backgroundTap') {
      widget.onBackgroundTap?.call();
    } else if (type == 'moving') {
      final kind = event['kind']?.toString();
      final id = event['id']?.toString();
      final x = (event['x'] as num?)?.toDouble();
      final y = (event['y'] as num?)?.toDouble();
      if (kind != null && id != null && x != null && y != null) {
        widget.onMoveObject?.call(kind, id, x, y);
      }
    } else if (type == 'moveEnd') {
      final kind = event['kind']?.toString();
      final id = event['id']?.toString();
      final x = (event['x'] as num?)?.toDouble();
      final y = (event['y'] as num?)?.toDouble();
      if (kind != null && id != null) {
        if (x != null && y != null) {
          widget.onMoveObject?.call(kind, id, x, y);
        }
        widget.onMoveEnd?.call(kind, id);
      }
    } else if (type == 'movePending') {
      final x = (event['x'] as num?)?.toDouble();
      final y = (event['y'] as num?)?.toDouble();
      if (x != null && y != null) {
        widget.onUpdatePendingPlacement?.call(x, y);
      }
    }
  }

  double _currentAnimatedVitality() {
    if (_vitalityTransitionStart == null) {
      _displayedVitality = _targetVitality;
      return _displayedVitality;
    }
    const durationMs = 1200.0;
    final elapsedMs =
        DateTime.now().difference(_vitalityTransitionStart!).inMilliseconds;
    final rawT = (elapsedMs / durationMs).clamp(0.0, 1.0);
    final eased = Curves.easeInOutCubic.transform(rawT);
    _displayedVitality =
        _fromVitality + (_targetVitality - _fromVitality) * eased;
    if (rawT >= 1.0) {
      _vitalityTransitionStart = null;
      _displayedVitality = _targetVitality;
    }
    return _displayedVitality;
  }

  @override
  void dispose() {
    _loopController.dispose();
    super.dispose();
  }

  void _resetCamera() {
    if (GardenWebGLView.isSupported) {
      _webGLController.resetCamera();
    }
    setState(() {
      _zoomFocusTarget = null;
      _camera = const GardenCamera3D();
    });
  }

  void _adjustZoom(double delta) {
    if (GardenWebGLView.isSupported) {
      _webGLController.zoom(delta);
    }
    setState(() {
      final nextDist = (_camera.distance + delta).clamp(3.6, 15.8);
      Vec3 nextTarget = _camera.target;
      if (delta < 0 && _zoomFocusTarget != null) {
        nextTarget = _zoomFocusTarget!;
      } else if (delta > 0 && nextDist > 12.0) {
        nextTarget = Vec3.lerp(_camera.target, const Vec3(0, 0.35, -0.1), 0.25);
      }
      _camera = _camera.copyWith(distance: nextDist, target: nextTarget);
    });
  }

  ProjectedHitTarget? _findObjectAt(Offset pos, Size size) {
    final selectedId = widget.selectedPlant?.id ?? widget.selectedDecoration?.id;
    return Garden3DRenderer.findClosestObjectAt(
      tap: pos,
      size: size,
      camera: _camera,
      state: widget.gardenState,
      preferredSelectedId: selectedId,
    );
  }

  void _selectHitObject(ProjectedHitTarget hit) {
    if (hit.kind == 'plant' && hit.id != null) {
      final found =
          widget.gardenState.plants.where((p) => p.id == hit.id).toList();
      if (found.isNotEmpty) {
        widget.onSelectPlant(found.first);
      }
    } else if (hit.kind == 'decor' && hit.id != null) {
      final found =
          widget.gardenState.decorations.where((d) => d.id == hit.id).toList();
      if (found.isNotEmpty) {
        widget.onSelectDecoration(found.first);
      }
    }
  }

  void _handleTapUp(TapUpDetails details, Size size) {
    final pos = details.localPosition;

    if (widget.pendingPlacement != null) {
      final pct = _camera.screenToGardenPercent(pos, size);
      if (pct != null) {
        final constrained =
            Offset(pct.dx.clamp(8.0, 92.0), pct.dy.clamp(12.0, 88.0));
        setState(() => _placementPreviewPercent = constrained);
        widget.onUpdatePendingPlacement?.call(constrained.dx, constrained.dy);
      }
      return;
    }

    if (widget.activePlacementType != null) {
      final pct = _camera.screenToGardenPercent(pos, size);
      if (pct != null) {
        setState(() => _placementPreviewPercent = pct);
        widget.onPlaceObject(pct.dx, pct.dy);
      }
      return;
    }

    final objectHit = _findObjectAt(pos, size);
    if (objectHit != null) {
      final pct = _camera.screenToGardenPercent(pos, size);
      if (pct != null) {
        final w = GardenCamera3D.gardenPercentToWorld(pct.dx, pct.dy);
        _zoomFocusTarget = Vec3(w.x, w.y + 0.42, w.z);
      }
      _selectHitObject(objectHit);
      return;
    }

    final tapPct = _camera.screenToGardenPercent(pos, size);
    if (tapPct != null) {
      final w = GardenCamera3D.gardenPercentToWorld(tapPct.dx, tapPct.dy);
      _zoomFocusTarget = Vec3(w.x, w.y + 0.35, w.z);
    }

    // Check ambient wildlife/pond interaction when tapping open meadow
    for (final hit in _hitTargets) {
      if (hit.kind == 'plant' || hit.kind == 'decor') continue;
      if ((hit.center - pos).distance <= max(hit.radius, 24.0)) {
        if (!widget.isEditMode && hit.kind == 'butterfly') {
          setState(() => _butterflyActive = true);
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) setState(() => _butterflyActive = false);
          });
          return;
        } else if (!widget.isEditMode && hit.kind == 'bird') {
          setState(() => _birdActive = true);
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) setState(() => _birdActive = false);
          });
          return;
        } else if (!widget.isEditMode && hit.kind == 'rabbit') {
          setState(() => _rabbitActive = true);
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) setState(() => _rabbitActive = false);
          });
          return;
        } else if (!widget.isEditMode && hit.kind == 'pond') {
          setState(() => _koiActive = true);
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) setState(() => _koiActive = false);
          });
          return;
        }
      }
    }

    if (widget.selectedPlant != null || widget.selectedDecoration != null) {
      widget.onClearSelection?.call();
    }
    widget.onBackgroundTap?.call();
  }

  void _handleLongPressStart(LongPressStartDetails details) {
    if (_lastSize == null) return;
    if (widget.pendingPlacement != null) {
      _draggingPendingPlacement = true;
      final pct = _camera.screenToGardenPercent(details.localPosition, _lastSize!);
      if (pct != null) {
        widget.onUpdatePendingPlacement?.call(pct.dx, pct.dy);
      }
      return;
    }
    if (widget.activePlacementType != null) return;
    final hit = _findObjectAt(details.localPosition, _lastSize!);
    if (hit != null && hit.id != null) {
      _draggingKind = hit.kind;
      _draggingId = hit.id;
      _selectHitObject(hit);
      final pct = _camera.screenToGardenPercent(details.localPosition, _lastSize!);
      if (pct != null) {
        setState(() => _placementPreviewPercent = pct);
      }
    }
  }

  void _handleLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (_lastSize == null) return;
    if (_draggingPendingPlacement && widget.pendingPlacement != null) {
      final pct = _camera.screenToGardenPercent(details.localPosition, _lastSize!);
      if (pct != null) {
        widget.onUpdatePendingPlacement?.call(pct.dx, pct.dy);
      }
      return;
    }
    if (_draggingId == null ||
        _draggingKind == null ||
        widget.onMoveObject == null) {
      return;
    }
    final pct = _camera.screenToGardenPercent(details.localPosition, _lastSize!);
    if (pct != null) {
      final constrained = _draggingKind == 'plant'
          ? GardenTerrainMath.clampPlantPosition(pct.dx, pct.dy)
          : Offset(pct.dx.clamp(8.0, 92.0), pct.dy.clamp(12.0, 88.0));
      setState(() => _placementPreviewPercent = constrained);
      widget.onMoveObject!(
          _draggingKind!, _draggingId!, constrained.dx, constrained.dy);
    }
  }

  void _handleLongPressEnd(LongPressEndDetails details) {
    _finishDragging();
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _startScaleDistance = _camera.distance;
    _lastScaleRotation = 0.0;
    _lastFocalPoint = details.localFocalPoint;
    _wasMultiTouch = details.pointerCount >= 2;
    if (_wasMultiTouch) {
      _draggingId = null;
      _draggingKind = null;
      return;
    }

    if (widget.pendingPlacement != null &&
        details.pointerCount == 1 &&
        _lastSize != null) {
      final pWorld = GardenCamera3D.gardenPercentToWorld(
        widget.pendingPlacement!.x,
        widget.pendingPlacement!.y,
      );
      final proj = _camera.project(pWorld, _lastSize!);
      if (proj != null &&
          (proj.offset - details.localFocalPoint).distance <= 68.0) {
        _draggingPendingPlacement = true;
        return;
      }
    }

    if (widget.pendingPlacement == null &&
        widget.activePlacementType == null &&
        details.pointerCount == 1 &&
        _lastSize != null &&
        (widget.isEditMode || widget.isMoveToolActive)) {
      final hit = _findObjectAt(details.localFocalPoint, _lastSize!);
      if (hit != null && hit.id != null) {
        _draggingKind = hit.kind;
        _draggingId = hit.id;
        _selectHitObject(hit);
      }
    }
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    if (_draggingPendingPlacement &&
        widget.pendingPlacement != null &&
        details.pointerCount == 1 &&
        _lastSize != null) {
      final pct =
          _camera.screenToGardenPercent(details.localFocalPoint, _lastSize!);
      if (pct != null) {
        widget.onUpdatePendingPlacement?.call(pct.dx, pct.dy);
      }
      _lastFocalPoint = details.localFocalPoint;
      return;
    }

    if (_draggingId != null &&
        _draggingKind != null &&
        widget.onMoveObject != null &&
        details.pointerCount == 1 &&
        _lastSize != null) {
      final pct =
          _camera.screenToGardenPercent(details.localFocalPoint, _lastSize!);
      if (pct != null) {
        final constrained = _draggingKind == 'plant'
            ? GardenTerrainMath.clampPlantPosition(pct.dx, pct.dy)
            : Offset(pct.dx.clamp(8.0, 92.0), pct.dy.clamp(12.0, 88.0));
        setState(() => _placementPreviewPercent = constrained);
        widget.onMoveObject!(
            _draggingKind!, _draggingId!, constrained.dx, constrained.dy);
      }
      _lastFocalPoint = details.localFocalPoint;
      return;
    }

    setState(() {
      if (details.pointerCount >= 2) {
        _wasMultiTouch = true;
        final nextDist = (_startScaleDistance / details.scale).clamp(3.6, 15.8);
        Vec3 nextTarget = _camera.target;
        if (details.scale > 1.02 && _lastSize != null) {
          final midPct = _camera.screenToGardenPercent(
            details.localFocalPoint,
            _lastSize!,
          );
          if (midPct != null) {
            final w = GardenCamera3D.gardenPercentToWorld(midPct.dx, midPct.dy);
            final focusVec = Vec3(w.x, w.y + 0.35, w.z);
            _zoomFocusTarget = focusVec;
            nextTarget = Vec3.lerp(_camera.target, focusVec, 0.22);
          }
        } else if (nextDist > 12.0) {
          nextTarget = Vec3.lerp(_camera.target, const Vec3(0, 0.35, -0.1), 0.14);
        }
        double dRot = details.rotation - _lastScaleRotation;
        if (dRot > pi) dRot -= 2 * pi;
        if (dRot < -pi) dRot += 2 * pi;
        _lastScaleRotation = details.rotation;
        _camera = _camera.copyWith(
          distance: nextDist,
          azimuth: _camera.azimuth + dRot,
          target: nextTarget,
        );
      } else if (_lastFocalPoint != null && !_wasMultiTouch) {
        final delta = details.localFocalPoint - _lastFocalPoint!;
        final panScale = _camera.distance * 0.00145;
        final rightX = cos(_camera.azimuth);
        final rightZ = -sin(_camera.azimuth);
        final fwdX = -sin(_camera.azimuth);
        final fwdZ = -cos(_camera.azimuth);
        final nextX = (_camera.target.x - (rightX * delta.dx + fwdX * (-delta.dy)) * panScale)
            .clamp(-5.5, 5.5);
        final nextZ = (_camera.target.z - (rightZ * delta.dx + fwdZ * (-delta.dy)) * panScale)
            .clamp(-5.5, 5.5);
        final nextTarget = Vec3(
          nextX,
          GardenTerrainMath.heightAt(nextX, nextZ) + 0.35,
          nextZ,
        );
        _zoomFocusTarget = nextTarget;
        _camera = _camera.copyWith(target: nextTarget);
      }
      _lastFocalPoint = details.localFocalPoint;
    });
  }

  void _handleScaleEnd(ScaleEndDetails details) {
    _wasMultiTouch = false;
    _finishDragging();
  }

  void _finishDragging() {
    if (_draggingPendingPlacement) {
      setState(() => _draggingPendingPlacement = false);
    }
    if (_draggingId != null && _draggingKind != null) {
      final kind = _draggingKind!;
      final id = _draggingId!;
      setState(() {
        _draggingId = null;
        _draggingKind = null;
        _placementPreviewPercent = null;
      });
      widget.onMoveEnd?.call(kind, id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final viewportHeight =
        screenWidth < 380 ? 345.0 : (screenWidth > 700 ? 430.0 : 395.0);
    final isPlacementMode =
        widget.pendingPlacement != null || widget.activePlacementType != null;
    final bool isDraggingNow = _draggingId != null || _draggingPendingPlacement;
    final showPondHalo = (widget.pendingPlacement != null &&
            widget.pendingPlacement!.entry.isPlant) ||
        (widget.activePlacementType != null &&
            widget.activePlacementType!.startsWith('plant:')) ||
        (_draggingKind == 'plant');
    final bool useWebGL = GardenWebGLView.isSupported;

    final String guidanceText = _draggingPendingPlacement
        ? 'Positioning ${widget.pendingPlacement?.entry.name ?? "Object"}...'
        : isDraggingNow
            ? 'Dragging Object Across Garden...'
            : widget.pendingPlacement != null
                ? 'Tap Grass or Drag Preview • Orbit Freely'
                : widget.isMoveToolActive
                    ? 'Drag Selected Object to Move'
                    : widget.isEditMode
                        ? 'Edit Mode • Drag Item or Orbit'
                        : 'Drag to Pan • Pinch & Twist to Zoom/Rotate';

    return SizedBox(
      height: viewportHeight,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          _lastSize = size;

          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) {
              _activePointers++;
              widget.onViewportTouchChanged?.call(true);
            },
            onPointerUp: (_) {
              _activePointers = max(0, _activePointers - 1);
              if (_activePointers == 0) {
                widget.onViewportTouchChanged?.call(false);
              }
            },
            onPointerCancel: (_) {
              _activePointers = max(0, _activePointers - 1);
              if (_activePointers == 0) {
                widget.onViewportTouchChanged?.call(false);
              }
            },
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: useWebGL
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: GardenWebGLView(
                            controller: _webGLController,
                            initialState: _buildWebGLStatePayload(),
                            onSceneEvent: _handleWebGLEvent,
                          ),
                        ),
                        Container(
                          color: const Color(0xFF141A29),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      (isDraggingNow ||
                                              widget.isEditMode ||
                                              widget.isMoveToolActive)
                                          ? Icons.open_with_rounded
                                          : Icons.threesixty_rounded,
                                      size: 14,
                                      color: widget.isMoveToolActive
                                          ? const Color(0xFF34D399)
                                          : widget.isEditMode
                                              ? const Color(0xFFFBBF24)
                                              : Colors.white70,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        guidanceText,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (widget.onToggleObjectBadges != null) ...[
                                InkWell(
                                  onTap: widget.onToggleObjectBadges,
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: widget.showObjectBadges
                                          ? AppColors.primary
                                          : Colors.white.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          widget.showObjectBadges
                                              ? Icons.label_rounded
                                              : Icons.label_outline_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          widget.showObjectBadges
                                              ? 'Labels On'
                                              : 'Labels',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              _cameraButton(
                                icon: Icons.add_rounded,
                                tooltip: 'Zoom In',
                                onTap: () => _adjustZoom(-1.2),
                              ),
                              const SizedBox(width: 4),
                              _cameraButton(
                                icon: Icons.remove_rounded,
                                tooltip: 'Zoom Out',
                                onTap: () => _adjustZoom(1.2),
                              ),
                              const SizedBox(width: 4),
                              _cameraButton(
                                icon: Icons.center_focus_strong_rounded,
                                tooltip: 'Reset 3D Angle',
                                onTap: _resetCamera,
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (d) => _handleTapUp(d, size),
                          onLongPressStart: _handleLongPressStart,
                          onLongPressMoveUpdate: _handleLongPressMoveUpdate,
                          onLongPressEnd: _handleLongPressEnd,
                          onScaleStart: _handleScaleStart,
                          onScaleUpdate: _handleScaleUpdate,
                          onScaleEnd: _handleScaleEnd,
                          child: AnimatedBuilder(
                            animation: _loopController,
                            builder: (context, _) {
                              final t = DateTime.now()
                                      .difference(_mountTime)
                                      .inMilliseconds /
                                  1000.0;
                              if (widget.wateringPlantId != null) {
                                _wateringAnimProgress =
                                    (_wateringAnimProgress + 0.03) % 1.0;
                              }
                              return CustomPaint(
                                size: size,
                                painter: Garden3DRenderer(
                                  gardenState: widget.gardenState,
                                  camera: _camera,
                                  timeSeconds: t,
                                  wateringProgress: _wateringAnimProgress,
                                  flowerVitality: _currentAnimatedVitality(),
                                  selectedPlant: widget.selectedPlant,
                                  selectedDecoration: widget.selectedDecoration,
                                  wateringPlantId: widget.wateringPlantId,
                                  butterflyActive: _butterflyActive,
                                  birdActive: _birdActive,
                                  rabbitActive: _rabbitActive,
                                  koiActive: _koiActive,
                                  richnessLevel: widget.richnessLevel,
                                  isEditMode: widget.isEditMode ||
                                      widget.isMoveToolActive ||
                                      isDraggingNow,
                                  showPondExclusionHalo: showPondHalo,
                                  placementPreviewPercent:
                                      _placementPreviewPercent,
                                  pendingPlacement: widget.pendingPlacement,
                                  showObjectBadges: widget.showObjectBadges,
                                  simplified3D: widget.simplified3D,
                                  hitTargetsOut: _hitTargets,
                                ),
                              );
                            },
                          ),
                        ),

                        // Top 3D Guidance Pill
                        Positioned(
                          top: 12,
                          left: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: (isDraggingNow || widget.isMoveToolActive)
                                  ? const Color(0xFF10B981).withOpacity(0.92)
                                  : widget.isEditMode
                                      ? const Color(0xFFD97706).withOpacity(0.9)
                                      : Colors.black.withOpacity(0.45),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  (isDraggingNow ||
                                          widget.isEditMode ||
                                          widget.isMoveToolActive)
                                      ? Icons.open_with_rounded
                                      : Icons.threesixty_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  guidanceText,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Optional Object Labels Toggle in Top-Right of 3D Viewport
                        if (widget.onToggleObjectBadges != null)
                          Positioned(
                            top: 12,
                            right: 12,
                            child: Material(
                              color: widget.showObjectBadges
                                  ? AppColors.primary.withValues(alpha: 0.92)
                                  : Colors.black.withOpacity(0.45),
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                onTap: widget.onToggleObjectBadges,
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        widget.showObjectBadges
                                            ? Icons.label_rounded
                                            : Icons.label_outline_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        widget.showObjectBadges
                                            ? 'Labels On'
                                            : 'Labels',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // Quick Camera Controls
                        Positioned(
                          bottom: 12,
                          right: 12,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _cameraButton(
                                icon: Icons.add_rounded,
                                tooltip: 'Zoom In',
                                onTap: () => _adjustZoom(-1.2),
                              ),
                              const SizedBox(height: 6),
                              _cameraButton(
                                icon: Icons.remove_rounded,
                                tooltip: 'Zoom Out',
                                onTap: () => _adjustZoom(1.2),
                              ),
                              const SizedBox(height: 6),
                              _cameraButton(
                                icon: Icons.center_focus_strong_rounded,
                                tooltip: 'Reset 3D Angle',
                                onTap: _resetCamera,
                              ),
                            ],
                          ),
                        ),

                        // Placement Mode Prompt
                        if (isPlacementMode && widget.pendingPlacement == null)
                          Positioned(
                            top: 46,
                            left: 14,
                            right: 14,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.95),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.touch_app_rounded,
                                      color: Colors.white, size: 18),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      widget.activePlacementType!
                                              .startsWith('plant:')
                                          ? 'Tap grassy meadow (outside pond) to plant'
                                          : 'Tap meadow or path to place decoration',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _cameraButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withOpacity(0.45),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, color: Colors.white, size: 18),
          ),
        ),
      ),
    );
  }
}
