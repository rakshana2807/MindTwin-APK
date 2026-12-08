import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../services/firebase/firebase_storage_service.dart';
import '../../../../services/media/media_file_helper.dart';

/// Plays a local private MP4 file or authenticated Firebase Storage private stream.
class VideoPlayerBox extends StatefulWidget {
  final String? localFilePath;
  final String? storagePath;
  final String? ownerUid;
  final bool audioEnabled;
  final double height;

  const VideoPlayerBox({
    super.key,
    this.localFilePath,
    this.storagePath,
    this.ownerUid,
    this.audioEnabled = true,
    this.height = 240,
  });

  @override
  State<VideoPlayerBox> createState() => _VideoPlayerBoxState();
}

class _VideoPlayerBoxState extends State<VideoPlayerBox> {
  VideoPlayerController? _controller;
  bool _isInitializing = true;
  String? _errorText;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant VideoPlayerBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.localFilePath != widget.localFilePath ||
        oldWidget.storagePath != widget.storagePath) {
      _disposeController();
      _initController();
    }
  }

  Future<void> _initController() async {
    setState(() {
      _isInitializing = true;
      _errorText = null;
      _isPlaying = false;
    });

    try {
      VideoPlayerController? ctrl;
      if (widget.localFilePath != null &&
          widget.localFilePath!.isNotEmpty &&
          !kIsWeb &&
          await mediaFileExists(widget.localFilePath)) {
        ctrl = createLocalVideoController(widget.localFilePath!);
      } else if (widget.storagePath != null &&
          widget.storagePath!.isNotEmpty &&
          widget.ownerUid != null &&
          widget.ownerUid!.isNotEmpty) {
        final source = await FirebaseStorageService.getAuthenticatedPlaybackSource(
          uid: widget.ownerUid!,
          storagePath: widget.storagePath!,
        );
        if (source != null) {
          ctrl = VideoPlayerController.networkUrl(
            source.uri,
            httpHeaders: source.headers,
          );
        }
      }

      if (ctrl == null) {
        if (mounted) {
          setState(() {
            _isInitializing = false;
            _errorText = kIsWeb
                ? 'Local mobile recordings are playable on Android devices or once synced to Firebase Storage.'
                : 'Video file not stored locally yet and Firebase Storage is not configured or reachable.';
          });
        }
        return;
      }

      await ctrl.initialize();
      ctrl.addListener(_onPlayerTick);
      if (mounted) {
        setState(() {
          _controller = ctrl;
          _isInitializing = false;
        });
      } else {
        await ctrl.dispose();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _errorText = 'Playback unavailable in this environment ($e).';
        });
      }
    }
  }

  void _onPlayerTick() {
    final c = _controller;
    if (c == null || !mounted) return;
    if (c.value.isPlaying != _isPlaying) {
      setState(() => _isPlaying = c.value.isPlaying);
    }
  }

  void _disposeController() {
    _controller?.removeListener(_onPlayerTick);
    _controller?.dispose();
    _controller = null;
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c = _controller;

    return Container(
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF141522),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: _isInitializing
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : (_errorText != null || c == null)
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.videocam_off_rounded,
                        color: Color(0xFF9CA3AF),
                        size: 36,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _errorText ?? 'Video preview unavailable.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFFD1D5DB),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: AspectRatio(
                        aspectRatio: c.value.aspectRatio > 0
                            ? c.value.aspectRatio
                            : 3 / 4,
                        child: VideoPlayer(c),
                      ),
                    ),
                    Positioned.fill(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            if (c.value.isPlaying) {
                              c.pause();
                            } else {
                              if (c.value.position >= c.value.duration) {
                                c.seekTo(Duration.zero);
                              }
                              c.play();
                            }
                          },
                          child: Center(
                            child: AnimatedOpacity(
                              opacity: _isPlaying ? 0.0 : 1.0,
                              duration: const Duration(milliseconds: 180),
                              child: Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.56),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  _isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 32,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.56),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            InkWell(
                              onTap: () {
                                if (c.value.isPlaying) {
                                  c.pause();
                                } else {
                                  c.play();
                                }
                              },
                              child: Icon(
                                _isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: VideoProgressIndicator(
                                c,
                                allowScrubbing: true,
                                colors: const VideoProgressColors(
                                  playedColor: AppColors.primary,
                                  bufferedColor: Colors.white38,
                                  backgroundColor: Colors.white24,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ValueListenableBuilder<VideoPlayerValue>(
                              valueListenable: c,
                              builder: (_, val, __) => Text(
                                '${_fmt(val.position)} / ${_fmt(val.duration)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
