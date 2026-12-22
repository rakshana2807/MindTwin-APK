import 'dart:convert';
import 'package:intl/intl.dart';
import '../../features/digital_twin/domain/digital_twin_model.dart';
import '../../features/garden/domain/garden_models.dart';
import '../../features/insights/domain/wellness_report_model.dart';
import 'report_pdf_writer_stub.dart'
    if (dart.library.io) 'report_pdf_writer_io.dart'
    if (dart.library.js_interop) 'report_pdf_writer_web.dart' as pdf_writer;

class ExportedReportResult {
  final String filePath;
  final String fileName;
  final int byteCount;
  final String plainSummary;

  const ExportedReportResult({
    required this.filePath,
    required this.fileName,
    required this.byteCount,
    required this.plainSummary,
  });
}

class ReportExportService {
  /// Formats a human-readable plain-text wellness report summary.
  static String formatPlainSummary(
    WellnessReportModel report, {
    DigitalTwinModel? twin,
    DigitalGardenState? garden,
    String? userName,
    DateTime? generatedAt,
  }) {
    final now = generatedAt ?? DateTime.now();
    final generatedLabel = DateFormat('MMM d, yyyy • h:mm a').format(now);
    final profileName = userName?.trim().isNotEmpty == true
        ? userName!.trim()
        : 'Wellness User';
    final avgIntensity =
        report.moodTrendData.isEmpty && report.averageMoodIntensity == 0
            ? 'No check-ins recorded'
            : '${report.averageMoodIntensity.toStringAsFixed(1)}/10';
    final wellbeing = twin != null
        ? '${twin.wellbeingScore.toInt()}/100 (${twin.wellbeingLabel})'
        : 'N/A';
    final sanctuaryXp = garden?.lifetimeGardenXP ?? report.gardenXP;
    final sanctuaryPlants = garden?.plants.length ?? report.gardenPlantsCount;

    final buffer = StringBuffer()
      ..writeln('MindTwin AI - ${report.type} Wellness Report')
      ..writeln('Generated: $generatedLabel')
      ..writeln('Profile: $profileName')
      ..writeln('Period: ${report.dateRange}')
      ..writeln('----------------------------------------')
      ..writeln('EMOTIONAL & DIGITAL TWIN')
      ..writeln('Dominant Mood: ${report.dominantMood}')
      ..writeln('Avg Mood Intensity: $avgIntensity')
      ..writeln('Mood Check-ins Logged: ${report.moodCheckInsCount}')
      ..writeln('Wellbeing Index: $wellbeing')
      ..writeln('Current Reflection Streak: ${twin?.checkinStreak ?? 0} days')
      ..writeln('')
      ..writeln('PHYSIOLOGICAL BIOMETRICS')
      ..writeln(
        report.averageHeartRate > 0
            ? 'Average Heart Rate: ${report.averageHeartRate.toStringAsFixed(1)} bpm'
            : 'Average Heart Rate: No wearable telemetry recorded',
      )
      ..writeln(
        report.averageSpo2 > 0
            ? 'Average SpO2: ${report.averageSpo2.toStringAsFixed(1)}%'
            : 'Average SpO2: No wearable telemetry recorded',
      )
      ..writeln(
        report.averageEda > 0
            ? 'Average EDA: ${report.averageEda.toStringAsFixed(2)} uS'
            : 'Average EDA: No wearable telemetry recorded',
      )
      ..writeln('Tracked Movement Steps: ${report.totalSteps}')
      ..writeln('')
      ..writeln('ACTIVITIES & DIGITAL GARDEN')
      ..writeln(
          'Wellness Practices Completed: ${report.activitiesCompletedCount}')
      ..writeln('Sanctuary XP Earned: $sanctuaryXp XP')
      ..writeln('Sanctuary Plants: $sanctuaryPlants')
      ..writeln('')
      ..writeln('RECOMMENDATIONS');

    if (report.recommendations.isEmpty) {
      buffer.writeln('- Log check-ins regularly to unlock personalized insights.');
    } else {
      for (final rec in report.recommendations) {
        buffer.writeln('- $rec');
      }
    }

    buffer
      ..writeln('')
      ..writeln(
        'Disclaimer: MindTwin AI summarizes self-reported and sensor-assisted wellness trends and does not provide medical diagnosis.',
      );

    return buffer.toString();
  }

  /// Builds a styled, multi-section, multi-page-capable PDF 1.4 document
  /// without external package dependencies.
  static List<int> buildPdfBytes(
    WellnessReportModel report, {
    DigitalTwinModel? twin,
    DigitalGardenState? garden,
    String? userName,
    DateTime? generatedAt,
  }) {
    final now = generatedAt ?? DateTime.now();
    final generatedLabel = DateFormat('MMM d, yyyy - h:mm a').format(now);
    final profileName = userName?.trim().isNotEmpty == true
        ? userName!.trim()
        : 'Wellness User';
    final avgIntensity =
        report.moodTrendData.isEmpty && report.averageMoodIntensity == 0
            ? 'No check-ins recorded'
            : '${report.averageMoodIntensity.toStringAsFixed(1)}/10';
    final wellbeing = twin != null
        ? '${twin.wellbeingScore.toInt()}/100 (${twin.wellbeingLabel})'
        : 'N/A';
    final sanctuaryXp = garden?.lifetimeGardenXP ?? report.gardenXP;
    final sanctuaryPlants = garden?.plants.length ?? report.gardenPlantsCount;

    final hrText = report.averageHeartRate > 0
        ? '${report.averageHeartRate.toStringAsFixed(1)} bpm'
        : 'No wearable telemetry recorded';
    final spo2Text = report.averageSpo2 > 0
        ? '${report.averageSpo2.toStringAsFixed(1)}%'
        : 'No wearable telemetry recorded';
    final edaText = report.averageEda > 0
        ? '${report.averageEda.toStringAsFixed(2)} uS'
        : 'No wearable telemetry recorded';
    final recs = report.recommendations.isEmpty
        ? const ['Log check-ins regularly to unlock personalized insights.']
        : report.recommendations;

    final items = <_PdfLayoutItem>[
      const _PdfSpacer(6),
      _PdfMetaBox(
        rows: [
          MapEntry('Profile', profileName),
          MapEntry('Reporting Period', report.dateRange),
          MapEntry('Generated', generatedLabel),
        ],
      ),
      const _PdfSpacer(10),
      const _PdfSectionHeader('Emotional & Digital Twin'),
      _PdfMetricRow('Dominant Mood', report.dominantMood),
      _PdfMetricRow('Avg Mood Intensity', avgIntensity),
      _PdfMetricRow('Mood Check-ins Logged', '${report.moodCheckInsCount}'),
      _PdfMetricRow('Wellbeing Index', wellbeing),
      _PdfMetricRow(
        'Reflection Streak',
        '${twin?.checkinStreak ?? 0} days',
      ),
      const _PdfSpacer(10),
      const _PdfSectionHeader('Physiological Biometrics'),
      _PdfMetricRow('Average Heart Rate', hrText),
      _PdfMetricRow('Average SpO2', spo2Text),
      _PdfMetricRow('Average EDA', edaText),
      _PdfMetricRow('Tracked Movement Steps', '${report.totalSteps}'),
      const _PdfSpacer(10),
      const _PdfSectionHeader('Activities & Digital Garden'),
      _PdfMetricRow(
        'Wellness Practices Completed',
        '${report.activitiesCompletedCount}',
      ),
      _PdfMetricRow('Sanctuary XP Earned', '$sanctuaryXp XP'),
      _PdfMetricRow('Sanctuary Plants', '$sanctuaryPlants'),
      const _PdfSpacer(10),
      const _PdfSectionHeader('Recommendations'),
      for (final rec in recs)
        for (final line in _wrapText(
          '- ${_toPdfAscii(rec)}',
          maxChars: 84,
          subsequentPrefix: '  ',
        ))
          _PdfBodyLine(line),
      const _PdfSpacer(12),
      const _PdfDisclaimerBox(
        'Disclaimer: MindTwin AI summarizes self-reported and sensor-assisted '
        'wellness trends and does not provide medical diagnosis.',
      ),
    ];

    // Paginate items into 612x792 US Letter pages with 48pt margins
    const double leftMargin = 48;
    const double contentWidth = 516;
    const double bottomLimit = 64;
    final pages = <List<String>>[];
    var currentCommands = <String>[];
    double y = _drawHeaderBanner(
      currentCommands,
      reportType: report.type,
      leftMargin: leftMargin,
      contentWidth: contentWidth,
    );

    void startNextPage() {
      pages.add(currentCommands);
      currentCommands = <String>[];
      y = _drawContinuationHeader(
        currentCommands,
        reportType: report.type,
        leftMargin: leftMargin,
        contentWidth: contentWidth,
      );
    }

    for (final item in items) {
      final needed = item.height;
      if (y - needed < bottomLimit) {
        startNextPage();
      }
      y = item.render(
        currentCommands,
        y: y,
        leftMargin: leftMargin,
        contentWidth: contentWidth,
      );
    }
    pages.add(currentCommands);

    // Append page numbers to every page
    final pageCount = pages.length;
    for (int i = 0; i < pageCount; i++) {
      final cmds = pages[i];
      cmds.add('0.88 0.91 0.95 RG 0.7 w 48 46 m 564 46 l S');
      cmds.add('BT /F1 8.5 Tf 0.42 0.46 0.53 rg 48 32 Td '
          '(${_escapePdfString('MindTwin AI Wellness Report - Confidential Personal Summary')}) Tj ET');
      final pageLabel = 'Page ${i + 1} of $pageCount';
      cmds.add('BT /F2 8.5 Tf 0.42 0.46 0.53 rg 512 32 Td '
          '(${_escapePdfString(pageLabel)}) Tj ET');
    }

    return _assemblePdfDocument(pages);
  }

  static double _drawHeaderBanner(
    List<String> cmds, {
    required String reportType,
    required double leftMargin,
    required double contentWidth,
  }) {
    // Deep MindTwin blue header banner (y=708..768)
    cmds.add('0.145 0.388 0.922 rg $leftMargin 708 $contentWidth 60 re f');
    cmds.add('BT /F2 17 Tf 1 1 1 rg ${leftMargin + 16} 742 Td '
        '(MindTwin AI) Tj ET');
    final subtitle = _toPdfAscii('MindTwin AI - $reportType Wellness Report');
    cmds.add('BT /F1 11 Tf 0.86 0.92 1.0 rg ${leftMargin + 16} 722 Td '
        '(${_escapePdfString(subtitle)}) Tj ET');
    return 696;
  }

  static double _drawContinuationHeader(
    List<String> cmds, {
    required String reportType,
    required double leftMargin,
    required double contentWidth,
  }) {
    final title = _toPdfAscii('MindTwin AI - $reportType Wellness Report');
    cmds.add('BT /F2 10 Tf 0.145 0.388 0.922 rg $leftMargin 754 Td '
        '(${_escapePdfString(title)}) Tj ET');
    cmds.add('0.88 0.91 0.95 RG 0.8 w $leftMargin 746 m ${leftMargin + contentWidth} 746 l S');
    return 730;
  }

  static List<int> _assemblePdfDocument(List<List<String>> pages) {
    // Object IDs:
    // 1: Catalog
    // 2: Pages
    // 3: Font F1 (Helvetica)
    // 4: Font F2 (Helvetica-Bold)
    // 5..: alternating Page object and Content stream object
    final objects = <String>[];
    final pageCount = pages.length;
    final pageObjIds = <int>[];
    for (int i = 0; i < pageCount; i++) {
      pageObjIds.add(5 + i * 2);
    }
    final kidsStr = pageObjIds.map((id) => '$id 0 R').join(' ');

    objects.add('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
    objects.add('2 0 obj\n<< /Type /Pages /Kids [$kidsStr] /Count $pageCount >>\nendobj\n');
    objects.add('3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n');
    objects.add('4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>\nendobj\n');

    for (int i = 0; i < pageCount; i++) {
      final pageId = 5 + i * 2;
      final contentId = pageId + 1;
      final streamStr = pages[i].join('\n');
      final streamLen = ascii.encode(streamStr).length;

      objects.add(
        '$pageId 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
        '/Contents $contentId 0 R /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> >>\nendobj\n',
      );
      objects.add(
        '$contentId 0 obj\n<< /Length $streamLen >>\nstream\n$streamStr\nendstream\nendobj\n',
      );
    }

    final pdfBuffer = StringBuffer()..write('%PDF-1.4\n');
    final offsets = <int>[0];
    for (final obj in objects) {
      offsets.add(ascii.encode(pdfBuffer.toString()).length);
      pdfBuffer.write(obj);
    }

    final xrefOffset = ascii.encode(pdfBuffer.toString()).length;
    pdfBuffer
      ..write('xref\n')
      ..write('0 ${objects.length + 1}\n')
      ..write('0000000000 65535 f \n');
    for (int i = 1; i <= objects.length; i++) {
      final offStr = offsets[i].toString().padLeft(10, '0');
      pdfBuffer.write('$offStr 00000 n \n');
    }

    pdfBuffer
      ..write('trailer\n')
      ..write('<< /Size ${objects.length + 1} /Root 1 0 R >>\n')
      ..write('startxref\n')
      ..write('$xrefOffset\n')
      ..write('%%EOF\n');

    return ascii.encode(pdfBuffer.toString());
  }

  static List<String> _wrapText(
    String input, {
    int maxChars = 84,
    String subsequentPrefix = '',
  }) {
    final asciiText = _toPdfAscii(input).trim();
    if (asciiText.length <= maxChars) return [asciiText];
    final lines = <String>[];
    var remaining = asciiText;
    var isFirst = true;
    while (remaining.length > maxChars) {
      var splitIdx = remaining.lastIndexOf(' ', maxChars);
      if (splitIdx <= 0) splitIdx = maxChars;
      final chunk = remaining.substring(0, splitIdx).trimRight();
      lines.add(isFirst ? chunk : '$subsequentPrefix$chunk');
      remaining = remaining.substring(splitIdx).trimLeft();
      isFirst = false;
    }
    if (remaining.isNotEmpty) {
      lines.add(isFirst ? remaining : '$subsequentPrefix$remaining');
    }
    return lines;
  }

  static Future<ExportedReportResult> exportReportToPdf(
    WellnessReportModel report, {
    DigitalTwinModel? twin,
    DigitalGardenState? garden,
    String? userName,
    Object? directoryOverride,
  }) async {
    final now = DateTime.now();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(now);
    final fileName =
        'mindtwin_${report.type.toLowerCase()}_report_$stamp.pdf';

    final bytes = buildPdfBytes(
      report,
      twin: twin,
      garden: garden,
      userName: userName,
      generatedAt: now,
    );
    final savedPath = await pdf_writer.writeReportPdfFile(
      bytes,
      fileName,
      directoryOverride: directoryOverride,
    );

    return ExportedReportResult(
      filePath: savedPath,
      fileName: fileName,
      byteCount: bytes.length,
      plainSummary: formatPlainSummary(
        report,
        twin: twin,
        garden: garden,
        userName: userName,
        generatedAt: now,
      ),
    );
  }

  static String _toPdfAscii(String input) {
    final sb = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 32 && rune <= 126) {
        sb.writeCharCode(rune);
      } else if (rune == 8226 || rune == 8212 || rune == 8211) {
        sb.write('-');
      } else if (rune == 181) {
        sb.write('u');
      }
    }
    return sb.toString();
  }

  static String _escapePdfString(String s) {
    return s
        .replaceAll('\\', '\\\\')
        .replaceAll('(', '\\(')
        .replaceAll(')', '\\)');
  }
}

abstract class _PdfLayoutItem {
  const _PdfLayoutItem();
  double get height;
  double render(
    List<String> cmds, {
    required double y,
    required double leftMargin,
    required double contentWidth,
  });
}

class _PdfSpacer extends _PdfLayoutItem {
  @override
  final double height;
  const _PdfSpacer(this.height);

  @override
  double render(
    List<String> cmds, {
    required double y,
    required double leftMargin,
    required double contentWidth,
  }) =>
      y - height;
}

class _PdfMetaBox extends _PdfLayoutItem {
  final List<MapEntry<String, String>> rows;
  const _PdfMetaBox({required this.rows});

  @override
  double get height => rows.length * 16.0 + 18.0;

  @override
  double render(
    List<String> cmds, {
    required double y,
    required double leftMargin,
    required double contentWidth,
  }) {
    final boxH = height;
    final boxBottom = y - boxH;
    cmds.add(
      '0.945 0.961 0.976 rg $leftMargin $boxBottom $contentWidth $boxH re f',
    );
    cmds.add(
      '0.796 0.835 0.882 RG 0.8 w $leftMargin $boxBottom $contentWidth $boxH re S',
    );
    var curY = y - 16;
    for (final entry in rows) {
      final k = ReportExportService._escapePdfString(
        ReportExportService._toPdfAscii('${entry.key}:'),
      );
      final v = ReportExportService._escapePdfString(
        ReportExportService._toPdfAscii(entry.value),
      );
      cmds.add('BT /F2 9.5 Tf 0.278 0.333 0.412 rg ${leftMargin + 12} $curY Td ($k) Tj ET');
      cmds.add('BT /F1 9.5 Tf 0.059 0.090 0.165 rg ${leftMargin + 135} $curY Td ($v) Tj ET');
      curY -= 16;
    }
    return boxBottom - 4;
  }
}

class _PdfSectionHeader extends _PdfLayoutItem {
  final String title;
  const _PdfSectionHeader(this.title);

  @override
  double get height => 24;

  @override
  double render(
    List<String> cmds, {
    required double y,
    required double leftMargin,
    required double contentWidth,
  }) {
    final clean = ReportExportService._escapePdfString(
      ReportExportService._toPdfAscii(title.toUpperCase()),
    );
    cmds.add('0.145 0.388 0.922 rg $leftMargin ${y - 11} 3 11 re f');
    cmds.add('BT /F2 10.5 Tf 0.114 0.306 0.847 rg ${leftMargin + 9} ${y - 10} Td ($clean) Tj ET');
    cmds.add('0.886 0.910 0.941 RG 0.8 w $leftMargin ${y - 17} m ${leftMargin + contentWidth} ${y - 17} l S');
    return y - height;
  }
}

class _PdfMetricRow extends _PdfLayoutItem {
  final String label;
  final String value;
  const _PdfMetricRow(this.label, this.value);

  @override
  double get height => 16;

  @override
  double render(
    List<String> cmds, {
    required double y,
    required double leftMargin,
    required double contentWidth,
  }) {
    final l = ReportExportService._escapePdfString(
      ReportExportService._toPdfAscii(label),
    );
    final v = ReportExportService._escapePdfString(
      ReportExportService._toPdfAscii(value),
    );
    cmds.add('BT /F2 9.5 Tf 0.278 0.333 0.412 rg ${leftMargin + 8} ${y - 11} Td ($l) Tj ET');
    cmds.add('BT /F1 9.5 Tf 0.059 0.090 0.165 rg ${leftMargin + 210} ${y - 11} Td ($v) Tj ET');
    return y - height;
  }
}

class _PdfBodyLine extends _PdfLayoutItem {
  final String text;
  const _PdfBodyLine(this.text);

  @override
  double get height => 15;

  @override
  double render(
    List<String> cmds, {
    required double y,
    required double leftMargin,
    required double contentWidth,
  }) {
    final clean = ReportExportService._escapePdfString(text);
    cmds.add('BT /F1 9.5 Tf 0.118 0.161 0.231 rg ${leftMargin + 8} ${y - 11} Td ($clean) Tj ET');
    return y - height;
  }
}

class _PdfDisclaimerBox extends _PdfLayoutItem {
  final String text;
  const _PdfDisclaimerBox(this.text);

  @override
  double get height => 42;

  @override
  double render(
    List<String> cmds, {
    required double y,
    required double leftMargin,
    required double contentWidth,
  }) {
    final lines = ReportExportService._wrapText(text, maxChars: 86);
    final boxH = lines.length * 13.0 + 14.0;
    final boxBottom = y - boxH;
    cmds.add('0.973 0.980 0.988 rg $leftMargin $boxBottom $contentWidth $boxH re f');
    cmds.add('0.886 0.910 0.941 RG 0.7 w $leftMargin $boxBottom $contentWidth $boxH re S');
    var curY = y - 15;
    for (final line in lines) {
      final clean = ReportExportService._escapePdfString(line);
      cmds.add('BT /F1 8.5 Tf 0.392 0.455 0.545 rg ${leftMargin + 10} $curY Td ($clean) Tj ET');
      curY -= 13;
    }
    return boxBottom - 4;
  }
}
