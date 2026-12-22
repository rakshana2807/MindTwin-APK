import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<String> writeReportPdfFile(
  List<int> bytes,
  String fileName, {
  Object? directoryOverride,
}) async {
  if (bytes.isEmpty) {
    throw StateError('Generated PDF is empty.');
  }

  final uint8 = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final blobParts = <web.BlobPart>[uint8.toJS].toJS;
  final blob = web.Blob(
    blobParts,
    web.BlobPropertyBag(type: 'application/pdf'),
  );
  final url = web.URL.createObjectURL(blob);

  try {
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download = fileName;
    anchor.style.display = 'none';
    final body = web.document.body;
    if (body == null) {
      throw StateError('Browser document body is unavailable for download.');
    }
    body.append(anchor);
    anchor.click();
    anchor.remove();
  } finally {
    Future<void>.delayed(const Duration(seconds: 5), () {
      web.URL.revokeObjectURL(url);
    });
  }

  return 'Downloads/$fileName';
}
