import 'dart:async';
import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/utils/date_formatter.dart';
import '../../../../../providers/app_providers.dart';
import '../../../domain/activity_models.dart';
import '../../../domain/cloud_drawing_model.dart';
import 'game_hud_widgets.dart';

class _CanvasSnapshot {
  final List<DrawingStrokeData> strokes;
  final List<PlacedCanvasElement> elements;

  const _CanvasSnapshot(this.strokes, this.elements);
}

enum _PaletteCategory {
  all('All'),
  basic('Basic'),
  pastel('Pastel'),
  vibrant('Vibrant'),
  deep('Deep'),
  warm('Warm'),
  cool('Cool'),
  neutral('Neutral');

  final String label;
  const _PaletteCategory(this.label);
}

class CloudDrawingWidget extends ConsumerStatefulWidget {
  final Function(int elapsedSeconds) onFinish;
  final GameDifficulty difficulty;
  final Function(int durationSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;
  final ValueChanged<bool>? onCanvasInteractionChanged;

  const CloudDrawingWidget({
    super.key,
    required this.onFinish,
    this.difficulty = GameDifficulty.gentle,
    this.onCompleteWithMetrics,
    this.onCanvasInteractionChanged,
  });

  @override
  ConsumerState<CloudDrawingWidget> createState() => _CloudDrawingWidgetState();
}

class _CloudDrawingWidgetState extends ConsumerState<CloudDrawingWidget> {
  final List<DrawingStrokeData> _strokes = [];
  final List<PlacedCanvasElement> _elements = [];
  final List<_CanvasSnapshot> _undoStack = [];
  final List<_CanvasSnapshot> _redoStack = [];
  final GlobalKey _canvasKey = GlobalKey();

  List<Offset>? _activePoints;
  String? _selectedElementId;
  String? _draggingElementId;
  Offset _dragGrabOffsetPx = Offset.zero;
  double _lastCanvasW = 300.0;
  double _lastCanvasH = 250.0;
  String _activeDrawingId = 'drw_${DateTime.now().microsecondsSinceEpoch}';
  String _drawingTitle = 'Cloud Sanctuary Sketch';

  Color _selectedColor = const Color(0xFF7C3AED);
  double _strokeWidth = 7.0;
  CloudBrushStyle _brushStyle = CloudBrushStyle.softCloud;
  bool _isEraser = false;
  bool _symmetryMirror = false;
  String _activeTray = 'brushes'; // 'brushes' | 'shapes' | 'emojis'
  _PaletteCategory _paletteCategory = _PaletteCategory.all;
  final List<Color> _customColors = [];
  String? _statusNotice;

  int _elapsedSeconds = 0;
  Timer? _timer;

  static const Map<_PaletteCategory, List<Color>> _categorizedColors = {
    _PaletteCategory.basic: [
      Color(0xFFFFFFFF),
      Color(0xFFFEF9C3),
      Color(0xFFEF4444),
      Color(0xFFF97316),
      Color(0xFFEAB308),
      Color(0xFF10B981),
      Color(0xFF0EA5E9),
      Color(0xFF2563EB),
      Color(0xFF7C3AED),
      Color(0xFF1E293B),
    ],
    _PaletteCategory.pastel: [
      Color(0xFFBAE6FD),
      Color(0xFFDDD6FE),
      Color(0xFFA7F3D0),
      Color(0xFFFED7AA),
      Color(0xFFFBCFE8),
      Color(0xFFFEF08A),
      Color(0xFFC7D2FE),
      Color(0xFFFECDD3),
    ],
    _PaletteCategory.vibrant: [
      Color(0xFF38BDF8),
      Color(0xFF059669),
      Color(0xFF84CC16),
      Color(0xFFF59E0B),
      Color(0xFFEC4899),
      Color(0xFFD946EF),
      Color(0xFF6366F1),
      Color(0xFFF43F5E),
    ],
    _PaletteCategory.deep: [
      Color(0xFF1E3A8A),
      Color(0xFF312E81),
      Color(0xFF581C87),
      Color(0xFF881337),
      Color(0xFF065F46),
      Color(0xFF115E59),
      Color(0xFF451A03),
      Color(0xFF0F172A),
    ],
    _PaletteCategory.warm: [
      Color(0xFFEA580C),
      Color(0xFFD97706),
      Color(0xFFFBBF24),
      Color(0xFFFDBA74),
      Color(0xFFE11D48),
      Color(0xFFC2410C),
      Color(0xFFB45309),
      Color(0xFFFB7185),
    ],
    _PaletteCategory.cool: [
      Color(0xFF7DD3FC),
      Color(0xFF2DD4BF),
      Color(0xFF34D399),
      Color(0xFF0284C7),
      Color(0xFF60A5FA),
      Color(0xFF4F46E5),
      Color(0xFF9333EA),
      Color(0xFF64748B),
    ],
    _PaletteCategory.neutral: [
      Color(0xFFFFFFFF),
      Color(0xFFF8FAFC),
      Color(0xFFE2E8F0),
      Color(0xFFCBD5E1),
      Color(0xFF94A3B8),
      Color(0xFF78716C),
      Color(0xFF334155),
      Color(0xFF0F172A),
    ],
  };

  List<Color> get _activeSwatches {
    if (_paletteCategory != _PaletteCategory.all) {
      return _categorizedColors[_paletteCategory] ?? const [];
    }
    final seen = <int>{};
    final result = <Color>[];
    void addUnique(Color c) {
      if (seen.add(c.toARGB32())) result.add(c);
    }
    for (final c in _customColors) {
      addUnique(c);
    }
    for (final cat in _PaletteCategory.values) {
      if (cat == _PaletteCategory.all) continue;
      for (final c in _categorizedColors[cat] ?? const <Color>[]) {
        addUnique(c);
      }
    }
    return result;
  }

  static const List<String> _emojis = [
    '☁️',
    '🌈',
    '✨',
    '🪷',
    '🦋',
    '🌙',
    '☀️',
    '💙',
    '🌿',
    '🕊️',
    '⭐',
    '🌸',
  ];

  static const List<(String id, String label, IconData icon)> _cloudShapes = [
    ('cloud', 'Cloud', Icons.cloud_rounded),
    ('moon', 'Moon', Icons.nightlight_round),
    ('star', 'Star', Icons.star_rounded),
    ('heart', 'Heart', Icons.favorite_rounded),
    ('sun', 'Sun', Icons.wb_sunny_rounded),
    ('wave', 'Wave', Icons.waves_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _symmetryMirror = widget.difficulty != GameDifficulty.gentle;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _pushUndoSnapshot() {
    _undoStack.add(
      _CanvasSnapshot(
        List<DrawingStrokeData>.from(_strokes),
        List<PlacedCanvasElement>.from(_elements),
      ),
    );
    if (_undoStack.length > 40) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(
      _CanvasSnapshot(
        List<DrawingStrokeData>.from(_strokes),
        List<PlacedCanvasElement>.from(_elements),
      ),
    );
    final prev = _undoStack.removeLast();
    setState(() {
      _strokes
        ..clear()
        ..addAll(prev.strokes);
      _elements
        ..clear()
        ..addAll(prev.elements);
      if (_selectedElementId != null &&
          !_elements.any((e) => e.id == _selectedElementId)) {
        _selectedElementId = null;
      }
      _draggingElementId = null;
      _statusNotice = null;
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(
      _CanvasSnapshot(
        List<DrawingStrokeData>.from(_strokes),
        List<PlacedCanvasElement>.from(_elements),
      ),
    );
    final next = _redoStack.removeLast();
    setState(() {
      _strokes
        ..clear()
        ..addAll(next.strokes);
      _elements
        ..clear()
        ..addAll(next.elements);
      _selectedElementId = null;
      _draggingElementId = null;
      _statusNotice = null;
    });
  }

  Future<void> _confirmAndClearCanvas() async {
    if (_strokes.isEmpty && _elements.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Canvas?'),
        content: const Text(
          'This removes all strokes and placed elements from the current canvas. You can still Undo if needed.',
        ),
        actions: [
          ResponsiveDialogActions(
            actions: [
              ResponsiveActionButtonSpec(
                label: 'Cancel',
                variant: ResponsiveButtonVariant.text,
                onPressed: () => Navigator.pop(ctx, false),
              ),
              ResponsiveActionButtonSpec(
                label: 'Clear Canvas',
                variant: ResponsiveButtonVariant.destructive,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ],
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _pushUndoSnapshot();
      setState(() {
        _strokes.clear();
        _elements.clear();
        _selectedElementId = null;
        _draggingElementId = null;
        _activePoints = null;
        _statusNotice = 'Canvas cleared (Undo available).';
      });
    }
  }

  void _addElement({
    required String kind,
    required String value,
  }) {
    _pushUndoSnapshot();
    final jitterX = 0.5 + (Random().nextDouble() - 0.5) * 0.24;
    final jitterY = 0.5 + (Random().nextDouble() - 0.5) * 0.24;
    final el = PlacedCanvasElement(
      id: 'el_${DateTime.now().microsecondsSinceEpoch}',
      kind: kind,
      value: value,
      x: jitterX.clamp(0.15, 0.85),
      y: jitterY.clamp(0.18, 0.82),
      scale: kind == 'shape' ? 1.25 : 1.0,
      colorValue: _selectedColor.toARGB32(),
    );
    setState(() {
      _elements.add(el);
      _selectedElementId = el.id;
      _isEraser = false;
      _statusNotice = 'Added $value — drag on canvas to move or resize below.';
    });
  }

  PlacedCanvasElement? get _selectedElement {
    if (_selectedElementId == null) return null;
    for (final el in _elements) {
      if (el.id == _selectedElementId) return el;
    }
    return null;
  }

  double _visualSizeFor(PlacedCanvasElement element) =>
      44.0 * element.scale.clamp(0.55, 2.6);

  double _frameSizeFor(PlacedCanvasElement element) =>
      _visualSizeFor(element) + 10.0;

  double _hitTargetSizeFor(PlacedCanvasElement element) =>
      max(68.0, _visualSizeFor(element) + 28.0);

  void _selectColor(Color color) {
    final selIdx = _selectedElementId == null
        ? -1
        : _elements.indexWhere((e) => e.id == _selectedElementId);
    final selEl = selIdx >= 0 ? _elements[selIdx] : null;
    final canRecolorSelected = selEl != null &&
        selEl.kind == 'shape' &&
        selEl.colorValue != color.toARGB32();
    if (canRecolorSelected) {
      _pushUndoSnapshot();
    }
    setState(() {
      _selectedColor = color;
      _isEraser = false;
      if (canRecolorSelected) {
        _elements[selIdx] = selEl.copyWith(colorValue: color.toARGB32());
        _statusNotice = 'Updated ${selEl.value} colour.';
      }
    });
  }

  Future<void> _openCustomColorPicker() async {
    var hsl = HSLColor.fromColor(_selectedColor);
    final picked = await showDialog<Color>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currentColor = hsl.toColor();
          final hex =
              '#${currentColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
          final shades = [
            hsl.withLightness(0.84).withSaturation(min(1.0, hsl.saturation)).toColor(),
            hsl.withLightness(0.62).toColor(),
            hsl.withLightness(0.46).toColor(),
            hsl.withLightness(0.28).toColor(),
          ];
          return AlertDialog(
            title: const Text('Custom Colour'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: currentColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.18),
                            width: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hex,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const Text(
                              'Tap shades or adjust sliders',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: shades.map((shade) {
                      return GestureDetector(
                        onTap: () => setDialogState(
                          () => hsl = HSLColor.fromColor(shade),
                        ),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: shade,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: shade.toARGB32() == currentColor.toARGB32()
                                  ? AppColors.primary
                                  : Colors.black.withValues(alpha: 0.16),
                              width:
                                  shade.toARGB32() == currentColor.toARGB32()
                                      ? 2.5
                                      : 1.2,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  const Text('Hue', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  Slider(
                    value: hsl.hue,
                    min: 0,
                    max: 360,
                    onChanged: (v) =>
                        setDialogState(() => hsl = hsl.withHue(v)),
                  ),
                  const Text('Saturation', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  Slider(
                    value: hsl.saturation,
                    min: 0,
                    max: 1,
                    onChanged: (v) =>
                        setDialogState(() => hsl = hsl.withSaturation(v)),
                  ),
                  const Text('Lightness', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  Slider(
                    value: hsl.lightness.clamp(0.08, 0.94),
                    min: 0.08,
                    max: 0.94,
                    onChanged: (v) =>
                        setDialogState(() => hsl = hsl.withLightness(v)),
                  ),
                ],
              ),
            ),
            actions: [
              ResponsiveDialogActions(
                actions: [
                  ResponsiveActionButtonSpec(
                    label: 'Cancel',
                    variant: ResponsiveButtonVariant.text,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                  ResponsiveActionButtonSpec(
                    key: const Key('cd_apply_custom_color_btn'),
                    label: 'Use Colour',
                    variant: ResponsiveButtonVariant.primary,
                    onPressed: () => Navigator.pop(ctx, currentColor),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    _paletteCategory = _PaletteCategory.all;
    _customColors.removeWhere((c) => c.toARGB32() == picked.toARGB32());
    _customColors.insert(0, picked);
    if (_customColors.length > 10) _customColors.removeLast();
    _selectColor(picked);
  }

  Offset? _globalToCanvas(Offset globalPosition) {
    final renderObject = _canvasKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    return renderObject.globalToLocal(globalPosition);
  }

  Offset _clampElementNormalized(
    PlacedCanvasElement element,
    Offset centerPx,
    double canvasW,
    double canvasH,
  ) {
    final safeW = max(120.0, canvasW);
    final safeH = max(120.0, canvasH);
    final halfFrame = _frameSizeFor(element) / 2 + 2.0;
    final minX = min(safeW / 2, max(halfFrame, safeW * 0.05));
    final maxX = max(minX, min(safeW - halfFrame, safeW * 0.95));
    final minY = min(safeH / 2, max(halfFrame, safeH * 0.05));
    final maxY = max(minY, min(safeH - halfFrame, safeH * 0.95));

    final clampedX = centerPx.dx.clamp(minX, maxX);
    final clampedY = centerPx.dy.clamp(minY, maxY);
    return Offset(
      (clampedX / safeW).clamp(0.05, 0.95),
      (clampedY / safeH).clamp(0.05, 0.95),
    );
  }

  PlacedCanvasElement? _hitTestElement(
    Offset localCanvasPos,
    double canvasW,
    double canvasH,
  ) {
    final selectedIdx = _selectedElementId == null
        ? -1
        : _elements.indexWhere((e) => e.id == _selectedElementId);

    // 1. Elements painted strictly ABOVE the currently selected element win in
    //    their visual bounds so foreground items remain directly selectable.
    for (int i = _elements.length - 1; i > selectedIdx; i--) {
      final el = _elements[i];
      final center = Offset(el.x * canvasW, el.y * canvasH);
      final halfVis = _visualSizeFor(el) / 2 + 6.0;
      if ((localCanvasPos.dx - center.dx).abs() <= halfVis &&
          (localCanvasPos.dy - center.dy).abs() <= halfVis) {
        return el;
      }
    }

    // 2. Generous invisible touch halo around the currently selected object
    //    prevents small foreground objects over large shapes from slipping behind.
    if (selectedIdx >= 0) {
      final sel = _elements[selectedIdx];
      final selCenter = Offset(sel.x * canvasW, sel.y * canvasH);
      final selHalfHit = _hitTargetSizeFor(sel) / 2;
      if ((localCanvasPos.dx - selCenter.dx).abs() <= selHalfHit &&
          (localCanvasPos.dy - selCenter.dy).abs() <= selHalfHit) {
        return sel;
      }
    }

    // 3. Visual bounds in reverse z-order: topmost visible item wins.
    for (int i = _elements.length - 1; i >= 0; i--) {
      final el = _elements[i];
      final center = Offset(el.x * canvasW, el.y * canvasH);
      final halfVis = _visualSizeFor(el) / 2 + 6.0;
      if ((localCanvasPos.dx - center.dx).abs() <= halfVis &&
          (localCanvasPos.dy - center.dy).abs() <= halfVis) {
        return el;
      }
    }

    // 4. Fallback: closest object inside its expanded invisible touch halo (>= 68dp).
    PlacedCanvasElement? closest;
    double bestDistance = double.infinity;
    for (int i = _elements.length - 1; i >= 0; i--) {
      final el = _elements[i];
      final center = Offset(el.x * canvasW, el.y * canvasH);
      final halfHit = _hitTargetSizeFor(el) / 2;
      if ((localCanvasPos.dx - center.dx).abs() <= halfHit &&
          (localCanvasPos.dy - center.dy).abs() <= halfHit) {
        final dist = (localCanvasPos - center).distance;
        if (dist < bestDistance) {
          bestDistance = dist;
          closest = el;
        }
      }
    }
    return closest;
  }

  void _bringElementToFront(String id) {
    final idx = _elements.indexWhere((e) => e.id == id);
    if (idx < 0 || idx == _elements.length - 1) return;
    final item = _elements.removeAt(idx);
    _elements.add(item);
  }

  void _handleCanvasTap(Offset globalPosition) {
    final localPos = _globalToCanvas(globalPosition);
    if (localPos == null) return;
    final hit = _hitTestElement(localPos, _lastCanvasW, _lastCanvasH);
    if (hit != null) {
      setState(() {
        _bringElementToFront(hit.id);
        _selectedElementId = hit.id;
        _isEraser = false;
        _statusNotice = 'Selected ${hit.value} — drag anywhere around it to move.';
      });
    } else if (_selectedElementId != null) {
      setState(() {
        _selectedElementId = null;
        _statusNotice = null;
      });
    }
  }

  void _handleCanvasDragStart(Offset globalPosition) {
    final localPos = _globalToCanvas(globalPosition);
    if (localPos == null) return;

    final hit = _hitTestElement(localPos, _lastCanvasW, _lastCanvasH);
    if (hit != null) {
      _pushUndoSnapshot();
      setState(() {
        _bringElementToFront(hit.id);
        _draggingElementId = hit.id;
        _selectedElementId = hit.id;
        _activePoints = null;
        _isEraser = false;
        final centerPx = Offset(hit.x * _lastCanvasW, hit.y * _lastCanvasH);
        _dragGrabOffsetPx = centerPx - localPos;
        _statusNotice = 'Moving ${hit.value} — release when positioned.';
      });
      return;
    }

    _pushUndoSnapshot();
    final norm = Offset(
      (localPos.dx / _lastCanvasW).clamp(0.0, 1.0),
      (localPos.dy / _lastCanvasH).clamp(0.0, 1.0),
    );
    setState(() {
      _draggingElementId = null;
      _activePoints = [norm];
      _strokes.add(
        DrawingStrokeData(
          points: _activePoints!,
          colorValue: _selectedColor.toARGB32(),
          strokeWidth: _isEraser ? _strokeWidth * 2.2 : _strokeWidth,
          brushStyle: _brushStyleCode(),
          mirror: _symmetryMirror && !_isEraser,
          quadMirror: _symmetryMirror &&
              widget.difficulty == GameDifficulty.deepFocus &&
              !_isEraser,
        ),
      );
    });
  }

  void _handleCanvasDragUpdate(Offset globalPosition) {
    final localPos = _globalToCanvas(globalPosition);
    if (localPos == null) return;

    if (_draggingElementId != null) {
      final idx = _elements.indexWhere((e) => e.id == _draggingElementId);
      if (idx < 0) return;
      final current = _elements[idx];
      final targetCenter = localPos + _dragGrabOffsetPx;
      final clampedNorm = _clampElementNormalized(
        current,
        targetCenter,
        _lastCanvasW,
        _lastCanvasH,
      );
      setState(() {
        _elements[idx] = current.copyWith(
          x: clampedNorm.dx,
          y: clampedNorm.dy,
        );
      });
      return;
    }

    if (_activePoints == null) return;
    final norm = Offset(
      (localPos.dx / _lastCanvasW).clamp(0.0, 1.0),
      (localPos.dy / _lastCanvasH).clamp(0.0, 1.0),
    );
    setState(() => _activePoints!.add(norm));
  }

  void _handleCanvasDragEnd() {
    if (!mounted) return;
    setState(() {
      if (_draggingElementId != null) {
        _draggingElementId = null;
        _dragGrabOffsetPx = Offset.zero;
        final sel = _selectedElement;
        if (sel != null) {
          _statusNotice = 'Selected ${sel.value} — drag again, resize, or tap empty sky to deselect.';
        }
      }
      _activePoints = null;
    });
  }

  void _updateSelectedScale(double nextScale, {bool recordUndo = false}) {
    final idx = _elements.indexWhere((e) => e.id == _selectedElementId);
    if (idx < 0) return;
    if (recordUndo) _pushUndoSnapshot();
    final updatedScale = nextScale.clamp(0.55, 2.6);
    final candidate = _elements[idx].copyWith(scale: updatedScale);
    final reclamped = _clampElementNormalized(
      candidate,
      Offset(candidate.x * _lastCanvasW, candidate.y * _lastCanvasH),
      _lastCanvasW,
      _lastCanvasH,
    );
    setState(() {
      _elements[idx] = candidate.copyWith(
        x: reclamped.dx,
        y: reclamped.dy,
      );
    });
  }

  void _deselectElement() {
    if (_selectedElementId == null) return;
    setState(() {
      _selectedElementId = null;
      _draggingElementId = null;
      _statusNotice = null;
    });
  }

  void _removeSelectedElement() {
    if (_selectedElementId == null) return;
    _pushUndoSnapshot();
    setState(() {
      _elements.removeWhere((e) => e.id == _selectedElementId);
      _selectedElementId = null;
    });
  }

  Future<void> _saveCurrentDrawing() async {
    final uid = ref.read(currentUserIdProvider);
    final now = DateTime.now();
    final titleCtrl = TextEditingController(text: _drawingTitle);
    final chosenTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Cloud Drawing'),
        content: TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Artwork Title',
            hintText: 'Evening Sky, Calm Mandala...',
          ),
        ),
        actions: [
          ResponsiveDialogActions(
            actions: [
              ResponsiveActionButtonSpec(
                label: 'Cancel',
                variant: ResponsiveButtonVariant.text,
                onPressed: () => Navigator.pop(ctx),
              ),
              ResponsiveActionButtonSpec(
                label: 'Save',
                variant: ResponsiveButtonVariant.primary,
                onPressed: () => Navigator.pop(
                  ctx,
                  titleCtrl.text.trim().isEmpty
                      ? 'Cloud Sanctuary Sketch'
                      : titleCtrl.text.trim(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    titleCtrl.dispose();
    if (chosenTitle == null || !mounted) return;

    _drawingTitle = chosenTitle;
    final entry = CloudDrawingEntry(
      id: _activeDrawingId,
      userId: uid,
      title: _drawingTitle,
      strokes: List<DrawingStrokeData>.from(_strokes),
      elements: List<PlacedCanvasElement>.from(_elements),
      createdAt: now,
      updatedAt: now,
    );
    await ref.read(cloudDrawingsProvider.notifier).saveDrawing(entry);
    if (!mounted) return;
    setState(() {
      _statusNotice = 'Saved "$_drawingTitle" to your account.';
    });
  }

  Future<void> _openSavedDrawingsSheet() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return Consumer(
          builder: (context, innerRef, _) {
            final drawingsAsync = innerRef.watch(cloudDrawingsProvider);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.65,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.collections_rounded,
                              color: AppColors.primary),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Your Saved Drawings',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetCtx),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Flexible(
                        child: drawingsAsync.when(
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (e, _) => Text('Unable to load drawings: $e'),
                          data: (items) {
                            if (items.isEmpty) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 28),
                                child: Text(
                                  'No saved drawings yet. Tap Save Artwork below the canvas anytime.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              );
                            }
                            return ListView.separated(
                              shrinkWrap: true,
                              itemCount: items.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, idx) {
                                final d = items[idx];
                                return ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(
                                      color: isDark
                                          ? AppColors.darkDivider
                                          : AppColors.divider,
                                    ),
                                  ),
                                  leading: const CircleAvatar(
                                    backgroundColor: Color(0xFFE0ECFF),
                                    child: Icon(Icons.cloud_rounded,
                                        color: AppColors.primary),
                                  ),
                                  title: Text(
                                    d.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${d.strokes.length} strokes • ${d.elements.length} stamps • ${DateFormatter.timeAgo(d.updatedAt)}',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  onTap: () {
                                    Navigator.pop(sheetCtx);
                                    _loadDrawing(d);
                                  },
                                  trailing: IconButton(
                                    tooltip: 'Delete drawing',
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.errorRed,
                                    ),
                                    onPressed: () async {
                                      await innerRef
                                          .read(cloudDrawingsProvider.notifier)
                                          .deleteDrawing(d.id);
                                    },
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _loadDrawing(CloudDrawingEntry d) {
    _pushUndoSnapshot();
    setState(() {
      _activeDrawingId = d.id;
      _drawingTitle = d.title;
      _strokes
        ..clear()
        ..addAll(d.strokes);
      _elements
        ..clear()
        ..addAll(d.elements);
      _selectedElementId = null;
      _draggingElementId = null;
      _statusNotice = 'Reopened "${d.title}".';
    });
  }

  void _finishDrawing() {
    final secs = max(_elapsedSeconds, 15);
    final totalMarks = _strokes.length + _elements.length;
    final metrics = GameResultMetrics(
      score: (65 + totalMarks * 4).clamp(65, 100),
      maxScore: 100,
      difficulty: widget.difficulty,
      levelReached: 1,
      highlightLabel:
          '${_strokes.length} Strokes • ${_elements.length} Elements',
    );
    if (widget.onCompleteWithMetrics != null) {
      widget.onCompleteWithMetrics!(secs, metrics);
    } else {
      widget.onFinish(secs);
    }
  }

  String _brushStyleCode() {
    if (_isEraser) return 'eraser';
    switch (_brushStyle) {
      case CloudBrushStyle.softCloud:
        return 'soft';
      case CloudBrushStyle.glowMist:
        return 'glow';
      case CloudBrushStyle.sparkleSpray:
        return 'spray';
      case CloudBrushStyle.ribbonNib:
        return 'ribbon';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final savedDrawings = ref.watch(cloudDrawingsProvider).valueOrNull ?? const [];
    final selectedEl = _selectedElement;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellnessGameHeader(
          modeLabel: _symmetryMirror ? 'Mandala Sky' : 'Cloud Studio',
          elapsedSeconds: _elapsedSeconds,
          progressText: '${_strokes.length} strokes • ${_elements.length} items',
          difficulty: widget.difficulty,
        ),
        const SizedBox(height: 8),

        // Top Tool Actions: Undo, Redo, Eraser, Mirror, Clear, Saved Art
        Wrap(
          spacing: 4,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const Key('cd_undo_btn'),
                  onPressed: _undoStack.isEmpty ? null : _undo,
                  icon: const Icon(Icons.undo_rounded, size: 20),
                  tooltip: 'Undo',
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  key: const Key('cd_redo_btn'),
                  onPressed: _redoStack.isEmpty ? null : _redo,
                  icon: const Icon(Icons.redo_rounded, size: 20),
                  tooltip: 'Redo',
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  key: const Key('cd_clear_btn'),
                  onPressed: (_strokes.isEmpty && _elements.isEmpty)
                      ? null
                      : _confirmAndClearCanvas,
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  tooltip: 'Clear canvas',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Wrap(
              spacing: 4,
              children: [
                ChoiceChip(
                  key: const Key('cd_eraser_chip'),
                  label: const Text('Eraser', style: TextStyle(fontSize: 11)),
                  selected: _isEraser,
                  onSelected: (_) => setState(() => _isEraser = !_isEraser),
                ),
                ChoiceChip(
                  label: const Text('Mirror', style: TextStyle(fontSize: 11)),
                  selected: _symmetryMirror && !_isEraser,
                  onSelected: (_) => setState(() {
                    _symmetryMirror = !_symmetryMirror;
                    _isEraser = false;
                  }),
                ),
                ActionChip(
                  key: const Key('cd_reopen_btn'),
                  avatar: const Icon(Icons.folder_open_rounded, size: 15),
                  label: Text(
                    'Saved (${savedDrawings.length})',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onPressed: _openSavedDrawingsSheet,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Studio Mode Tabs: Brushes | Cloud Shapes | Emojis
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                key: const Key('cd_tab_brushes'),
                label: const Center(
                    child: Text('Brushes', style: TextStyle(fontSize: 11.5))),
                selected: _activeTray == 'brushes',
                onSelected: (_) => setState(() => _activeTray = 'brushes'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: ChoiceChip(
                key: const Key('cd_tab_shapes'),
                label: const Center(
                    child: Text('Shapes', style: TextStyle(fontSize: 11.5))),
                selected: _activeTray == 'shapes',
                onSelected: (_) => setState(() => _activeTray = 'shapes'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: ChoiceChip(
                key: const Key('cd_tab_emojis'),
                label: const Center(
                    child: Text('Emojis', style: TextStyle(fontSize: 11.5))),
                selected: _activeTray == 'emojis',
                onSelected: (_) => setState(() => _activeTray = 'emojis'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Context Tray (Brushes + Sizes | Cloud Shapes | Emoji Picker)
        if (_activeTray == 'brushes') ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 4,
                children: CloudBrushStyle.values.map((style) {
                  final active = !_isEraser && _brushStyle == style;
                  return ChoiceChip(
                    label:
                        Text(style.label, style: const TextStyle(fontSize: 10.5)),
                    selected: active,
                    onSelected: (_) => setState(() {
                      _brushStyle = style;
                      _isEraser = false;
                    }),
                  );
                }).toList(),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final sz in [4.0, 8.0, 14.0, 20.0])
                    GestureDetector(
                      onTap: () => setState(() => _strokeWidth = sz),
                      child: Container(
                        margin: const EdgeInsets.only(left: 4),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _strokeWidth == sz
                              ? AppColors.primary.withValues(alpha: 0.20)
                              : (isDark ? AppColors.darkSurface : Colors.white),
                          border: Border.all(
                            color: _strokeWidth == sz
                                ? AppColors.primary
                                : (isDark
                                    ? AppColors.darkDivider
                                    : AppColors.divider),
                          ),
                        ),
                        child: Center(
                          child: Container(
                            width: (sz * 0.72).clamp(4.0, 16.0),
                            height: (sz * 0.72).clamp(4.0, 16.0),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ] else if (_activeTray == 'shapes') ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _cloudShapes.map((shape) {
                final chipIconColor = !isDark &&
                        ThemeData.estimateBrightnessForColor(_selectedColor) ==
                            Brightness.light
                    ? AppColors.primary
                    : _selectedColor;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    key: Key('cd_shape_${shape.$1}'),
                    avatar: Icon(shape.$3, size: 16, color: chipIconColor),
                    label: Text(shape.$2, style: const TextStyle(fontSize: 11.5)),
                    onPressed: () => _addElement(kind: 'shape', value: shape.$1),
                  ),
                );
              }).toList(),
            ),
          ),
        ] else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _emojis.map((emoji) {
                return GestureDetector(
                  key: Key('cd_emoji_$emoji'),
                  onTap: () => _addElement(kind: 'emoji', value: emoji),
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color:
                            isDark ? AppColors.darkDivider : AppColors.divider,
                      ),
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 19)),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 8),

        // Interactive Canvas (Freehand Strokes + Movable/Resizable Elements)
        Container(
          height: (MediaQuery.sizeOf(context).height * 0.30)
              .clamp(200.0, 260.0)
              .toDouble(),
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? const [Color(0xFF17253B), Color(0xFF111B2D)]
                  : const [Color(0xFFEAF4FF), Color(0xFFF6FAFF)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? AppColors.darkDivider : AppColors.divider,
              width: 1.8,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: LayoutBuilder(
              key: _canvasKey,
              builder: (context, constraints) {
                final canvasW = max(120.0, constraints.maxWidth);
                final canvasH = max(120.0, constraints.maxHeight);
                _lastCanvasW = canvasW;
                _lastCanvasH = canvasH;

                return RawGestureDetector(
                  key: const Key('cd_canvas_gesture_area'),
                  behavior: HitTestBehavior.opaque,
                  gestures: <Type, GestureRecognizerFactory>{
                    _CanvasGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                            _CanvasGestureRecognizer>(
                      () => _CanvasGestureRecognizer(),
                      (_CanvasGestureRecognizer instance) {
                        instance
                          ..onTap = _handleCanvasTap
                          ..onDragStart = _handleCanvasDragStart
                          ..onDragUpdate = _handleCanvasDragUpdate
                          ..onDragEnd = _handleCanvasDragEnd
                          ..onPointerActiveChanged =
                              widget.onCanvasInteractionChanged;
                      },
                    ),
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Freehand Sketch Layer
                      CustomPaint(
                        painter: _CloudCanvasPainter(strokes: _strokes),
                        child: (_strokes.isEmpty && _elements.isEmpty)
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  child: Text(
                                    'Sketch clouds, add shapes, or place & drag emojis',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.expand(),
                      ),

                      // Movable & Resizable Elements Layer (Clouds, Shapes & Emojis)
                      for (int i = 0; i < _elements.length; i++)
                        _buildPlacedElementWidget(
                          element: _elements[i],
                          canvasW: canvasW,
                          canvasH: canvasH,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),

        // Selected Element Controls (Move/Resize/Deselect/Delete)
        if (selectedEl != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border:
                  Border.all(color: AppColors.primary.withValues(alpha: 0.30)),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'Selected: ${selectedEl.value}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: const Key('cd_resize_down'),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Shrink element',
                      icon: const Icon(Icons.remove_circle_outline_rounded,
                          size: 19),
                      onPressed: () => _updateSelectedScale(
                        selectedEl.scale - 0.25,
                        recordUndo: true,
                      ),
                    ),
                    SizedBox(
                      width: 84,
                      child: Slider(
                        value: selectedEl.scale.clamp(0.55, 2.6),
                        min: 0.55,
                        max: 2.6,
                        onChangeStart: (_) => _pushUndoSnapshot(),
                        onChanged: (v) => _updateSelectedScale(v),
                      ),
                    ),
                    IconButton(
                      key: const Key('cd_resize_up'),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Grow element',
                      icon:
                          const Icon(Icons.add_circle_outline_rounded, size: 19),
                      onPressed: () => _updateSelectedScale(
                        selectedEl.scale + 0.25,
                        recordUndo: true,
                      ),
                    ),
                    IconButton(
                      key: const Key('cd_deselect_btn'),
                      tooltip: 'Deselect element',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 19,
                        color: Color(0xFF059669),
                      ),
                      onPressed: _deselectElement,
                    ),
                    IconButton(
                      key: const Key('cd_remove_selected_btn'),
                      tooltip: 'Remove selected element',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 19,
                        color: AppColors.errorRed,
                      ),
                      onPressed: _removeSelectedElement,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        if (_statusNotice != null) ...[
          const SizedBox(height: 6),
          Text(
            _statusNotice!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF059669),
            ),
          ),
        ],
        const SizedBox(height: 8),

        // Expanded Categorized Color Palette & Custom Picker (below canvas)
        _buildExpandedColorPalette(isDark, selectedEl),
        const SizedBox(height: 12),

        // Save Drawing (persistent) & Complete Practice
        ResponsiveActionButtons(
          stackPrimaryFirst: true,
          minHeight: 48,
          actions: [
            ResponsiveActionButtonSpec(
              key: const Key('cd_save_drawing_btn'),
              label: 'Save Art',
              icon: Icons.bookmark_add_outlined,
              variant: ResponsiveButtonVariant.outlined,
              onPressed: (_strokes.isEmpty && _elements.isEmpty)
                  ? null
                  : _saveCurrentDrawing,
            ),
            ResponsiveActionButtonSpec(
              label: 'Complete & Reflect',
              icon: Icons.check_circle_outline_rounded,
              variant: ResponsiveButtonVariant.primary,
              onPressed: _finishDrawing,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildExpandedColorPalette(
    bool isDark,
    PlacedCanvasElement? selectedEl,
  ) {
    final swatches = _activeSwatches;
    final activeBorderColor =
        isDark ? AppColors.primaryLight : AppColors.primary;
    final isTintingShape = selectedEl != null && selectedEl.kind == 'shape';

    return Container(
      key: const Key('cd_expanded_palette'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurface
            : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkDivider : AppColors.divider,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 5,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ..._PaletteCategory.values.map((cat) {
                final active = _paletteCategory == cat;
                return InkWell(
                  key: Key('cd_palette_cat_${cat.name}'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => setState(() => _paletteCategory = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.primary
                          : (isDark
                              ? AppColors.darkCard
                              : const Color(0xFFF1F5F9)),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      cat.label,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            active ? FontWeight.w700 : FontWeight.w600,
                        color: active
                            ? Colors.white
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary),
                      ),
                    ),
                  ),
                );
              }),
              InkWell(
                key: const Key('cd_custom_color_btn'),
                borderRadius: BorderRadius.circular(999),
                onTap: _openCustomColorPicker,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFEC4899),
                        Color(0xFF7C3AED),
                        Color(0xFF0EA5E9),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.colorize_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Custom',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (isTintingShape) ...[
            const SizedBox(height: 5),
            Text(
              'Tap any colour to recolour selected ${selectedEl.value}',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: activeBorderColor,
              ),
            ),
          ],
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var index = 0; index < swatches.length; index++) ...[
                  if (index > 0) const SizedBox(width: 8),
                  Builder(
                    builder: (context) {
                      final color = swatches[index];
                      final isSelected = !_isEraser &&
                          _selectedColor.toARGB32() == color.toARGB32();
                      final checkColor =
                          ThemeData.estimateBrightnessForColor(color) ==
                                  Brightness.dark
                              ? Colors.white
                              : Colors.black87;
                      return Semantics(
                        label: 'Colour swatch',
                        selected: isSelected,
                        button: true,
                        child: GestureDetector(
                          key: Key('cd_swatch_${color.toARGB32()}'),
                          onTap: () => _selectColor(color),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            width: 38,
                            height: 38,
                            padding: EdgeInsets.all(isSelected ? 2.5 : 3.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? activeBorderColor
                                    : Colors.transparent,
                                width: 2.2,
                              ),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: (isDark ? Colors.white : Colors.black)
                                      .withValues(alpha: 0.18),
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: color.withValues(
                                      alpha: isSelected ? 0.38 : 0.16,
                                    ),
                                    blurRadius: isSelected ? 6 : 2,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: isSelected
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 15,
                                      color: checkColor,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlacedElementWidget({
    required PlacedCanvasElement element,
    required double canvasW,
    required double canvasH,
  }) {
    final isSelected = element.id == _selectedElementId;
    final isDragging = element.id == _draggingElementId;
    final visSize = _visualSizeFor(element);
    final frameSize = _frameSizeFor(element);
    final hitSize = _hitTargetSizeFor(element);
    final centerPx = Offset(element.x * canvasW, element.y * canvasH);
    final left = centerPx.dx - hitSize / 2;
    final top = centerPx.dy - hitSize / 2;

    Widget cornerDot() => Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.primary, width: 1.6),
          ),
        );

    return Positioned(
      left: left,
      top: top,
      width: hitSize,
      height: hitSize,
      child: Center(
        child: SizedBox(
          key: Key('cd_placed_${element.id}'),
          width: frameSize,
          height: frameSize,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Container(
                  decoration: isSelected
                      ? BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primary,
                            width: isDragging ? 2.6 : 2.1,
                          ),
                          color: AppColors.primary
                              .withValues(alpha: isDragging ? 0.20 : 0.12),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.22),
                              blurRadius: isDragging ? 12 : 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        )
                      : null,
                  child: Center(
                    child: element.kind == 'emoji'
                        ? Text(
                            element.value,
                            style: TextStyle(fontSize: 28 * element.scale),
                          )
                        : CustomPaint(
                            size: Size(visSize * 0.86, visSize * 0.86),
                            painter: _ShapeElementPainter(
                              shapeId: element.value,
                              color: Color(element.colorValue),
                            ),
                          ),
                  ),
                ),
              ),
              if (isSelected) ...[
                Positioned(left: -3, top: -3, child: cornerDot()),
                Positioned(right: -3, top: -3, child: cornerDot()),
                Positioned(left: -3, bottom: -3, child: cornerDot()),
                Positioned(right: -3, bottom: -3, child: cornerDot()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Immediate single-pointer recognizer for the Cloud Drawing canvas so mobile
/// drags and taps win cleanly against outer modal bottom-sheet scrollables.
class _CanvasGestureRecognizer extends OneSequenceGestureRecognizer {
  void Function(Offset globalPosition)? onTap;
  void Function(Offset globalPosition)? onDragStart;
  void Function(Offset globalPosition)? onDragUpdate;
  VoidCallback? onDragEnd;
  ValueChanged<bool>? onPointerActiveChanged;

  int? _activePointer;
  Offset? _downGlobal;
  bool _isDragging = false;
  static const double _dragSlop = 6.0;

  @override
  String get debugDescription => 'cloudCanvasGesture';

  @override
  bool isPointerAllowed(PointerDownEvent event) => _activePointer == null;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    // OneSequenceGestureRecognizer.addAllowedPointer already registers tracking
    // in PointerRouter, so calling startTrackingPointer again would duplicate routes.
    super.addAllowedPointer(event);
    _activePointer = event.pointer;
    _downGlobal = event.position;
    _isDragging = false;
    resolve(GestureDisposition.accepted);
    onPointerActiveChanged?.call(true);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _activePointer) return;

    if (event is PointerMoveEvent) {
      final down = _downGlobal;
      if (!_isDragging &&
          down != null &&
          (event.position - down).distance >= _dragSlop) {
        _isDragging = true;
        onDragStart?.call(down);
        onDragUpdate?.call(event.position);
      } else if (_isDragging) {
        onDragUpdate?.call(event.position);
      }
      return;
    }

    if (event is PointerUpEvent || event is PointerCancelEvent) {
      if (_isDragging) {
        onDragEnd?.call();
      } else if (event is PointerUpEvent) {
        onTap?.call(_downGlobal ?? event.position);
      }
      stopTrackingIfPointerNoLongerDown(event);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _activePointer = null;
    _downGlobal = null;
    _isDragging = false;
    onPointerActiveChanged?.call(false);
  }

  @override
  void dispose() {
    if (_activePointer != null) {
      _activePointer = null;
      _downGlobal = null;
      _isDragging = false;
      onPointerActiveChanged?.call(false);
    }
    super.dispose();
  }
}

class _ShapeElementPainter extends CustomPainter {
  final String shapeId;
  final Color color;

  const _ShapeElementPainter({required this.shapeId, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = color.withValues(alpha: 0.90)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = color == Colors.white
          ? const Color(0xFF93C5FD)
          : color.withValues(alpha: 0.98)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;
    final c = Offset(w / 2, h / 2);

    switch (shapeId) {
      case 'cloud':
        final p = Path()
          ..addOval(Rect.fromCircle(center: Offset(w * 0.34, h * 0.56), radius: w * 0.20))
          ..addOval(Rect.fromCircle(center: Offset(w * 0.52, h * 0.44), radius: w * 0.24))
          ..addOval(Rect.fromCircle(center: Offset(w * 0.68, h * 0.57), radius: w * 0.18))
          ..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.22, h * 0.52, w * 0.56, h * 0.24),
            Radius.circular(h * 0.12),
          ));
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        break;
      case 'sun':
        canvas.drawCircle(c, w * 0.24, fill);
        canvas.drawCircle(c, w * 0.24, stroke);
        for (int i = 0; i < 8; i++) {
          final a = (i * pi) / 4;
          canvas.drawLine(
            Offset(c.dx + cos(a) * w * 0.30, c.dy + sin(a) * h * 0.30),
            Offset(c.dx + cos(a) * w * 0.44, c.dy + sin(a) * h * 0.44),
            stroke,
          );
        }
        break;
      case 'moon':
        final outer = Path()..addOval(Rect.fromCircle(center: c, radius: w * 0.34));
        final cutout = Path()
          ..addOval(Rect.fromCircle(
            center: Offset(c.dx + w * 0.16, c.dy - h * 0.08),
            radius: w * 0.28,
          ));
        final crescent = Path.combine(PathOperation.difference, outer, cutout);
        canvas.drawPath(crescent, fill);
        canvas.drawPath(crescent, stroke);
        break;
      case 'heart':
        final p = Path()
          ..moveTo(w * 0.5, h * 0.80)
          ..cubicTo(w * 0.12, h * 0.56, w * 0.16, h * 0.22, w * 0.5, h * 0.36)
          ..cubicTo(w * 0.84, h * 0.22, w * 0.88, h * 0.56, w * 0.5, h * 0.80);
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        break;
      case 'wave':
        final p = Path()
          ..moveTo(w * 0.10, h * 0.56)
          ..quadraticBezierTo(w * 0.30, h * 0.32, w * 0.50, h * 0.56)
          ..quadraticBezierTo(w * 0.70, h * 0.80, w * 0.90, h * 0.54);
        canvas.drawPath(p, stroke..strokeWidth = 3.5);
        break;
      default: // star
        final p = Path();
        for (int i = 0; i < 10; i++) {
          final r = i.isEven ? w * 0.40 : w * 0.18;
          final a = -pi / 2 + i * pi / 5;
          final pt = Offset(c.dx + cos(a) * r, c.dy + sin(a) * r);
          if (i == 0) {
            p.moveTo(pt.dx, pt.dy);
          } else {
            p.lineTo(pt.dx, pt.dy);
          }
        }
        p.close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _ShapeElementPainter old) =>
      old.shapeId != shapeId || old.color != color;
}

class _CloudCanvasPainter extends CustomPainter {
  final List<DrawingStrokeData> strokes;

  const _CloudCanvasPainter({required this.strokes});

  void _drawStyleSegment(
    Canvas canvas,
    Size size,
    Offset a,
    Offset b,
    DrawingStrokeData stroke,
  ) {
    final baseColor = Color(stroke.colorValue);
    if (stroke.brushStyle == 'eraser') {
      final p = Paint()
        ..blendMode = BlendMode.clear
        ..strokeWidth = stroke.strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(a, b, p);
      return;
    }

    if (stroke.brushStyle == 'glow') {
      final aura = Paint()
        ..color = baseColor.withValues(alpha: 0.22)
        ..strokeWidth = stroke.strokeWidth * 2.1
        ..strokeCap = StrokeCap.round;
      final core = Paint()
        ..color = baseColor.withValues(alpha: 0.90)
        ..strokeWidth = stroke.strokeWidth * 0.85
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(a, b, aura);
      canvas.drawLine(a, b, core);
      return;
    }

    if (stroke.brushStyle == 'spray') {
      final p = Paint()
        ..color = baseColor.withValues(alpha: 0.72)
        ..style = PaintingStyle.fill;
      final r = stroke.strokeWidth * 0.22;
      final spread = stroke.strokeWidth * 0.95;
      final seed = (a.dx.toInt() * 31 + a.dy.toInt() * 17);
      final rand = Random(seed);
      for (int i = 0; i < 4; i++) {
        final dx = (rand.nextDouble() - 0.5) * spread * 2;
        final dy = (rand.nextDouble() - 0.5) * spread * 2;
        canvas.drawCircle(b + Offset(dx, dy), r, p);
      }
      return;
    }

    if (stroke.brushStyle == 'ribbon') {
      final p = Paint()
        ..color = baseColor.withValues(alpha: 0.88)
        ..strokeWidth = stroke.strokeWidth * 1.1
        ..strokeCap = StrokeCap.square;
      canvas.drawLine(a, b, p);
      return;
    }

    // Default: Soft Cloud
    final p = Paint()
      ..color = baseColor
      ..isAntiAlias = true
      ..strokeWidth = stroke.strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(a, b, p);
  }

  void _drawWithSymmetry(
    Canvas canvas,
    Size size,
    Offset a,
    Offset b,
    DrawingStrokeData stroke,
  ) {
    _drawStyleSegment(canvas, size, a, b, stroke);
    if (stroke.mirror) {
      _drawStyleSegment(
        canvas,
        size,
        Offset(size.width - a.dx, a.dy),
        Offset(size.width - b.dx, b.dy),
        stroke,
      );
    }
    if (stroke.quadMirror) {
      _drawStyleSegment(
        canvas,
        size,
        Offset(a.dx, size.height - a.dy),
        Offset(b.dx, size.height - b.dy),
        stroke,
      );
      _drawStyleSegment(
        canvas,
        size,
        Offset(size.width - a.dx, size.height - a.dy),
        Offset(size.width - b.dx, size.height - b.dy),
        stroke,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Isolate BlendMode.clear eraser strokes so gradient backdrop shows cleanly.
    canvas.saveLayer(Offset.zero & size, Paint());
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      if (stroke.points.length == 1) {
        final pt = Offset(
          stroke.points.first.dx * size.width,
          stroke.points.first.dy * size.height,
        );
        _drawWithSymmetry(canvas, size, pt, pt, stroke);
        continue;
      }
      for (int i = 0; i < stroke.points.length - 1; i++) {
        final a = Offset(
          stroke.points[i].dx * size.width,
          stroke.points[i].dy * size.height,
        );
        final b = Offset(
          stroke.points[i + 1].dx * size.width,
          stroke.points[i + 1].dy * size.height,
        );
        _drawWithSymmetry(canvas, size, a, b, stroke);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CloudCanvasPainter oldDelegate) => true;
}
