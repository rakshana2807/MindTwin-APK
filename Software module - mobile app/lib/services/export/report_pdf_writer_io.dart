import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const MethodChannel _pdfSaverChannel = MethodChannel('com.mindtwin.ai/pdf_saver');

Future<String> writeReportPdfFile(
  List<int> bytes,
  String fileName, {
  Object? directoryOverride,
}) async {
  if (bytes.isEmpty) {
    throw StateError('Generated PDF is empty.');
  }

  if (directoryOverride is Directory) {
    if (!await directoryOverride.exists()) {
      await directoryOverride.create(recursive: true);
    }
    final file = File('${directoryOverride.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  if (Platform.isAndroid) {
    try {
      final savedLocation = await _pdfSaverChannel.invokeMethod<String>(
        'savePdfToDownloads',
        {
          'fileName': fileName,
          'bytes': Uint8List.fromList(bytes),
        },
      );
      if (savedLocation != null && savedLocation.trim().isNotEmpty) {
        return savedLocation;
      }
    } on MissingPluginException {
      // Unit tests or non-Activity contexts fall back to standard IO paths below.
    }
  }

  Directory? targetDir;
  try {
    targetDir = await getDownloadsDirectory();
  } catch (_) {}
  if (targetDir == null && Platform.isAndroid) {
    try {
      targetDir = await getExternalStorageDirectory();
    } catch (_) {}
  }
  targetDir ??= await getApplicationDocumentsDirectory();

  if (!await targetDir.exists()) {
    await targetDir.create(recursive: true);
  }

  final file = File('${targetDir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
