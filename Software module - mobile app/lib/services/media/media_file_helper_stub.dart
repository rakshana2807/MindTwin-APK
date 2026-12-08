import 'dart:typed_data';
import 'package:video_player/video_player.dart';

Future<bool> mediaFileExists(String? path) async => false;

Future<String?> persistPrivateVideoCopy({
  required String sourceTempPath,
  required String uid,
  required String checkinId,
}) async =>
    sourceTempPath;

Future<Uint8List?> readMediaBytes(String path) async => null;

Future<void> deleteMediaFile(String? path) async {}

VideoPlayerController? createLocalVideoController(String path) =>
    VideoPlayerController.networkUrl(Uri.parse(path));
