Future<String> writeReportPdfFile(
  List<int> bytes,
  String fileName, {
  Object? directoryOverride,
}) async {
  return 'web-preview://$fileName (${bytes.length} bytes generated in memory; local file saving is Android-only)';
}
