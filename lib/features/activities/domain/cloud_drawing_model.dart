import 'dart:ui';

/// Serializable brush styles supported by the Cloud Drawing studio.
enum CloudBrushStyle {
  softCloud('Soft'),
  glowMist('Glow'),
  sparkleSpray('Sparkle'),
  ribbonNib('Ribbon');

  final String label;
  const CloudBrushStyle(this.label);
}

/// Serializable vector stroke stored in normalized (0..1) canvas coordinates.
class DrawingStrokeData {
  final List<Offset> points;
  final int colorValue;
  final double strokeWidth;
  final String brushStyle; // 'soft', 'glow', 'spray', 'ribbon', 'eraser'
  final bool mirror;
  final bool quadMirror;

  const DrawingStrokeData({
    required this.points,
    required this.colorValue,
    required this.strokeWidth,
    required this.brushStyle,
    this.mirror = false,
    this.quadMirror = false,
  });

  DrawingStrokeData copyWith({
    List<Offset>? points,
    int? colorValue,
    double? strokeWidth,
    String? brushStyle,
    bool? mirror,
    bool? quadMirror,
  }) {
    return DrawingStrokeData(
      points: points ?? this.points,
      colorValue: colorValue ?? this.colorValue,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      brushStyle: brushStyle ?? this.brushStyle,
      mirror: mirror ?? this.mirror,
      quadMirror: quadMirror ?? this.quadMirror,
    );
  }

  Map<String, dynamic> toMap() => {
        'points': points
            .map((p) => {'x': p.dx, 'y': p.dy})
            .toList(growable: false),
        'colorValue': colorValue,
        'strokeWidth': strokeWidth,
        'brushStyle': brushStyle,
        'mirror': mirror,
        'quadMirror': quadMirror,
      };

  factory DrawingStrokeData.fromMap(Map<String, dynamic> map) {
    final rawPts = map['points'] as List<dynamic>? ?? const [];
    final pts = <Offset>[];
    for (final item in rawPts) {
      if (item is Map) {
        final x = (item['x'] as num?)?.toDouble();
        final y = (item['y'] as num?)?.toDouble();
        if (x != null && y != null) {
          pts.add(Offset(x, y));
        }
      }
    }
    return DrawingStrokeData(
      points: pts,
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFFA78BFA,
      strokeWidth: (map['strokeWidth'] as num?)?.toDouble() ?? 7.0,
      brushStyle: map['brushStyle']?.toString() ?? 'soft',
      mirror: map['mirror'] == true,
      quadMirror: map['quadMirror'] == true,
    );
  }
}

/// Interactive placed emoji or vector cloud/shape element on Cloud Drawing canvas.
class PlacedCanvasElement {
  final String id;
  final String kind; // 'emoji' | 'shape'
  final String value; // Emoji glyph or shape id ('cloud', 'moon', 'star', 'heart', 'sun', 'rainbow')
  final double x; // Normalized 0.0..1.0
  final double y; // Normalized 0.0..1.0
  final double scale; // 0.5..2.6
  final int colorValue;

  const PlacedCanvasElement({
    required this.id,
    required this.kind,
    required this.value,
    required this.x,
    required this.y,
    this.scale = 1.0,
    this.colorValue = 0xFFFFFFFF,
  });

  PlacedCanvasElement copyWith({
    String? id,
    String? kind,
    String? value,
    double? x,
    double? y,
    double? scale,
    int? colorValue,
  }) {
    return PlacedCanvasElement(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      value: value ?? this.value,
      x: x ?? this.x,
      y: y ?? this.y,
      scale: scale ?? this.scale,
      colorValue: colorValue ?? this.colorValue,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'kind': kind,
        'value': value,
        'x': x,
        'y': y,
        'scale': scale,
        'colorValue': colorValue,
      };

  factory PlacedCanvasElement.fromMap(Map<String, dynamic> map) {
    return PlacedCanvasElement(
      id: map['id']?.toString() ?? 'el_${DateTime.now().microsecondsSinceEpoch}',
      kind: map['kind']?.toString() ?? 'emoji',
      value: map['value']?.toString() ?? '☁️',
      x: ((map['x'] as num?)?.toDouble() ?? 0.5).clamp(0.05, 0.95),
      y: ((map['y'] as num?)?.toDouble() ?? 0.5).clamp(0.05, 0.95),
      scale: ((map['scale'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.8),
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFFFFFFFF,
    );
  }
}

/// Persisted Cloud Drawing workspace belonging strictly to one user UID.
class CloudDrawingEntry {
  final String id;
  final String userId;
  final String title;
  final List<DrawingStrokeData> strokes;
  final List<PlacedCanvasElement> elements;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CloudDrawingEntry({
    required this.id,
    required this.userId,
    required this.title,
    required this.strokes,
    required this.elements,
    required this.createdAt,
    required this.updatedAt,
  });

  CloudDrawingEntry copyWith({
    String? id,
    String? userId,
    String? title,
    List<DrawingStrokeData>? strokes,
    List<PlacedCanvasElement>? elements,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CloudDrawingEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      strokes: strokes ?? this.strokes,
      elements: elements ?? this.elements,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'title': title,
        'strokes': strokes.map((s) => s.toMap()).toList(growable: false),
        'elements': elements.map((e) => e.toMap()).toList(growable: false),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory CloudDrawingEntry.fromMap(Map<String, dynamic> map) {
    final created = map['createdAt'] != null
        ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
        : DateTime.now();
    final updated = map['updatedAt'] != null
        ? DateTime.tryParse(map['updatedAt'].toString()) ?? created
        : created;
    final rawStrokes = map['strokes'] as List<dynamic>? ?? const [];
    final rawEls = map['elements'] as List<dynamic>? ?? const [];
    return CloudDrawingEntry(
      id: map['id']?.toString() ?? 'drw_${created.microsecondsSinceEpoch}',
      userId: map['userId']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Cloud Sketch',
      strokes: rawStrokes
          .whereType<Map>()
          .map((m) => DrawingStrokeData.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      elements: rawEls
          .whereType<Map>()
          .map((m) => PlacedCanvasElement.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      createdAt: created,
      updatedAt: updated,
    );
  }
}
