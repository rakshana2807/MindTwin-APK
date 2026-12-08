import 'dart:io';
import 'package:path_provider/path_provider.dart';

Future<String> writeReportPdfFile(
  List<int> bytes,
  String fileName, {
  Object? directoryOverride,
}) async {
  final Directory targetDir = (directoryOverride as Directory?) ??
      await getApplicationDocumentsDirectory();
  if (!await targetDir.exists()) {
    await targetDir.create(recursive: true);
  }

  final file = File('${targetDir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
