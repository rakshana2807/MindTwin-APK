import 'dart:convert';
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
  }) {
    final buffer = StringBuffer()
      ..writeln('MindTwin AI - ${report.type} Wellness Report')
      ..writeln('Generated: ${DateTime.now().toIso8601String()}')
      ..writeln('Profile: ${userName?.isNotEmpty == true ? userName : "Wellness User"}')
      ..writeln('Period: ${report.dateRange}')
      ..writeln('----------------------------------------')
      ..writeln('EMOTIONAL & DIGITAL TWIN')
      ..writeln('Dominant Mood: ${report.dominantMood}')
      ..writeln(
        'Avg Mood Intensity: ${report.moodTrendData.isEmpty && report.averageMoodIntensity == 0 ? "No check-ins recorded" : "${report.averageMoodIntensity}/10"}',
      )
      ..writeln('Mood Check-ins Logged: ${report.moodCheckInsCount}')
      ..writeln(
        'Wellbeing Index: ${twin != null ? "${twin.wellbeingScore.toInt()}/100 (${twin.wellbeingLabel})" : "N/A"}',
      )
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
      ..writeln('Wellness Practices Completed: ${report.activitiesCompletedCount}')
      ..writeln('Sanctuary XP Earned: ${garden?.lifetimeGardenXP ?? report.gardenXP} XP')
      ..writeln('Sanctuary Plants: ${garden?.plants.length ?? report.gardenPlantsCount}')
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

  /// Builds valid standards-compliant PDF 1.4 binary bytes without external dependencies.
  static List<int> buildPdfBytes(
    WellnessReportModel report, {
    DigitalTwinModel? twin,
    DigitalGardenState? garden,
    String? userName,
  }) {
    final summary = formatPlainSummary(
      report,
      twin: twin,
      garden: garden,
      userName: userName,
    );

    final rawLines = summary.split('\n');
    final wrappedLines = <String>[];
    for (final raw in rawLines) {
      final ascii = _toPdfAscii(raw);
      if (ascii.length <= 82) {
        wrappedLines.add(ascii);
      } else {
        var remaining = ascii;
        while (remaining.length > 82) {
          var splitIdx = remaining.lastIndexOf(' ', 82);
          if (splitIdx <= 0) splitIdx = 82;
          wrappedLines.add(remaining.substring(0, splitIdx).trimRight());
          remaining = remaining.substring(splitIdx).trimLeft();
        }
        if (remaining.isNotEmpty) wrappedLines.add(remaining);
      }
    }

    // Build single-page or multi-line PDF content stream cleanly (up to 48 lines fit cleanly on US Letter)
    final pageLines = wrappedLines.take(48).toList();
    if (pageLines.isEmpty) {
      pageLines.add('MindTwin AI Wellness Report');
    }
    final content = StringBuffer()
      ..writeln('BT')
      ..writeln('/F1 14 Tf')
      ..writeln('48 756 Td')
      ..writeln('(${_escapePdfString(pageLines.first)}) Tj')
      ..writeln('/F1 10 Tf')
      ..writeln('0 -20 Td');

    for (int i = 1; i < pageLines.length; i++) {
      content.writeln('(${_escapePdfString(pageLines[i])}) Tj');
      content.writeln('0 -14 Td');
    }
    content.writeln('ET');

    final streamStr = content.toString();
    final streamBytesLength = ascii.encode(streamStr).length;

    final objects = <String>[
      '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
      '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>\nendobj\n',
      '4 0 obj\n<< /Length $streamBytesLength >>\nstream\n$streamStr\nendstream\nendobj\n',
      '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
    ];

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

  static Future<ExportedReportResult> exportReportToPdf(
    WellnessReportModel report, {
    DigitalTwinModel? twin,
    DigitalGardenState? garden,
    String? userName,
    Object? directoryOverride,
  }) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final fileName =
        'mindtwin_${report.type.toLowerCase()}_report_$stamp.pdf';

    final bytes = buildPdfBytes(
      report,
      twin: twin,
      garden: garden,
      userName: userName,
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
