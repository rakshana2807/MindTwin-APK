import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

Future<bool> mediaFileExists(String? path) async {
  if (path == null || path.trim().isEmpty) return false;
  try {
    return await File(path).exists();
  } catch (_) {
    return false;
  }
}

Future<String?> persistPrivateVideoCopy({
  required String sourceTempPath,
  required String uid,
  required String checkinId,
}) async {
  try {
    final src = File(sourceTempPath);
    if (!await src.exists()) return null;
    final docsDir = await getApplicationDocumentsDirectory();
    final safeUid = uid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final targetDir = Directory('${docsDir.path}/video_checkins/$safeUid');
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    final destPath = '${targetDir.path}/$checkinId.mp4';
    if (src.path != destPath) {
      await src.copy(destPath);
      try {
        if (src.path.contains('tmp_vcheckin_')) {
          await src.delete();
        }
      } catch (_) {}
    }
    return destPath;
  } catch (_) {
    return sourceTempPath;
  }
}

Future<Uint8List?> readMediaBytes(String path) async {
  try {
    final file = File(path);
    if (!await file.exists()) return null;
    return await file.readAsBytes();
  } catch (_) {
    return null;
  }
}

Future<void> deleteMediaFile(String? path) async {
  if (path == null || path.trim().isEmpty) return;
  try {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {}
}

VideoPlayerController? createLocalVideoController(String path) {
  return VideoPlayerController.file(File(path));
}
