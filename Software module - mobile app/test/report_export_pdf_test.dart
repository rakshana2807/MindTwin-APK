import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindtwin_ai/features/digital_twin/domain/digital_twin_model.dart';
import 'package:mindtwin_ai/features/garden/domain/garden_models.dart';
import 'package:mindtwin_ai/features/insights/domain/wellness_report_model.dart';
import 'package:mindtwin_ai/services/export/report_export_service.dart';

void main() {
  group('ReportExportService PDF generation & device saving', () {
    test('generates styled PDF 1.4 with real dashboard/garden metrics and saves to file',
        () async {
      const report = WellnessReportModel(
        id: 'r1',
        type: 'Daily',
        dateRange: 'Dec 10, 2026',
        averageMoodIntensity: 7,
        dominantMood: 'Calm',
        moodCheckInsCount: 4,
        averageHeartRate: 0,
        averageSpo2: 0,
        averageEda: 0,
        totalSteps: 4200,
        activitiesCompletedCount: 3,
        gardenXP: 120,
        gardenPlantsCount: 2,
        hrTrendData: [],
        moodTrendData: [6.0, 7.0, 8.0, 7.0],
        activityTrendData: [1.0, 2.0],
        recommendations: [
          'Keep up your evening breathing sessions.',
          'Take a short screen break every 60 minutes.',
        ],
      );

      final twin = DigitalTwinModel.demoModel('u1').copyWith(
        wellbeingScore: 78,
        emotionalTrend: 'Improving',
        checkinStreak: 5,
      );

      final garden = DigitalGardenState.defaultState(ownerUid: 'u1').copyWith(
        lifetimeGardenXP: 580,
      );

      final tempDir = await Directory.systemTemp.createTemp('mindtwin_pdf_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final res = await ReportExportService.exportReportToPdf(
        report,
        twin: twin,
        garden: garden,
        userName: 'Rakshana',
        directoryOverride: tempDir,
      );

      expect(res.fileName, startsWith('mindtwin_daily_report_'));
      expect(res.fileName, endsWith('.pdf'));
      expect(res.filePath, isNot(contains('web-preview://')));
      expect(res.byteCount, greaterThan(500));

      final savedFile = File(res.filePath);
      expect(await savedFile.exists(), isTrue);

      final rawPdf = ascii.decode(await savedFile.readAsBytes());
      expect(rawPdf, startsWith('%PDF-1.4\n'));
      expect(rawPdf.trimRight(), endsWith('%%EOF'));
      expect(rawPdf, contains('MindTwin AI - Daily Wellness Report'));
      expect(rawPdf, contains('Rakshana'));
      expect(rawPdf, contains('Calm'));
      expect(rawPdf, contains('78/100'));
      expect(rawPdf, contains('5 days'));
      expect(rawPdf, contains('580 XP'));
      expect(rawPdf, contains('No wearable telemetry recorded'));
      expect(rawPdf, contains('Page 1 of 1'));
    });

    test('paginates cleanly across multiple pages with page numbers', () {
      final manyRecs = [
        for (int i = 1; i <= 26; i++)
          'Recommendation $i: Practice mindful breathing and take a balanced screen break during your afternoon routine.',
      ];
      final report = WellnessReportModel(
        id: 'r2',
        type: 'Daily',
        dateRange: 'Dec 10, 2026',
        averageHeartRate: 72.5,
        averageSpo2: 98.2,
        averageEda: 1.45,
        dominantMood: 'Neutral',
        averageMoodIntensity: 6,
        totalSteps: 3100,
        hrTrendData: const [72.0],
        moodTrendData: const [6.0, 7.0],
        activityTrendData: const [2.0],
        moodCheckInsCount: 2,
        activitiesCompletedCount: 2,
        gardenXP: 240,
        gardenPlantsCount: 3,
        recommendations: manyRecs,
      );

      final bytes = ReportExportService.buildPdfBytes(report, userName: 'Asha');
      final rawPdf = ascii.decode(bytes);
      expect(rawPdf, contains('/Count 2'));
      expect(rawPdf, contains('Page 1 of 2'));
      expect(rawPdf, contains('Page 2 of 2'));
    });
  });
}
