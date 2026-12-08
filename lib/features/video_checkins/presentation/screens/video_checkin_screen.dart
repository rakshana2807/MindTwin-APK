import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../../../../services/media/video_capture_service.dart';
import '../widgets/video_player_box.dart';

enum _CaptureStage {
  preparing,
  permissionRequired,
  unavailable,
  ready,
  recording,
  review,
  saving,
}

class VideoCheckinScreen extends ConsumerStatefulWidget {
  const VideoCheckinScreen({super.key});

  @override
  ConsumerState<VideoCheckinScreen> createState() => _VideoCheckinScreenState();
}

class _VideoCheckinScreenState extends ConsumerState<VideoCheckinScreen> {
  _CaptureStage _stage = _CaptureStage.preparing;
  String? _statusMessage;
  bool _permanentlyDenied = false;

  bool _audioEnabled = true;
  bool _transcriptionConsent = false;
  bool _allowInsightAndMindyUse = true;

  int _elapsedSeconds = 0;
  Timer? _recordTimer;
  String? _tempClipPath;
  int _clipDurationSeconds = 0;

  // Optional check-in reflection fields
  String? _selectedMood;
  int? _stressLevel;
  final List<String> _selectedTags = [];
  final _reflectionController = TextEditingController();
  final _transcriptController = TextEditingController();
  bool _isTranscribingLive = false;

  static const List<String> _moodOptions = [
    'Happy',
    'Calm',
    'Neutral',
    'Stressed',
    'Sad',
    'Anxious',
  ];

  static const List<String> _tagOptions = [
    'Reflective',
    'Overwhelmed',
    'Grateful',
    'Fatigued',
    'Focused',
    'Hopeful',
    'Work Pressure',
    'Rested',
  ];

  @override
  void initState() {
    super.initState();
    _prepareCameraSession();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _reflectionController.dispose();
    _transcriptController.dispose();
    _cleanupUnsavedSession();
    super.dispose();
  }

  Future<void> _cleanupUnsavedSession() async {
    final path = _tempClipPath;
    _tempClipPath = null;
    if (path != null) {
      await VideoCaptureService.bridge.discardTempFile(path);
    }
    await VideoCaptureService.bridge.disposeCamera();
  }

  Future<void> _prepareCameraSession() async {
    setState(() {
      _stage = _CaptureStage.preparing;
      _statusMessage = null;
      _permanentlyDenied = false;
    });

    final availability = await VideoCaptureService.bridge.checkAvailability();
    if (!mounted) return;
    if (!availability.available) {
      setState(() {
        _stage = _CaptureStage.unavailable;
        _statusMessage = availability.message ??
            'Front camera recording is unavailable on this device.';
      });
      return;
    }

    final perm = await VideoCaptureService.bridge.requestPermissions(
      requireMicrophone: _audioEnabled,
    );
    if (!mounted) return;
    if (!perm.cameraGranted) {
      setState(() {
        _stage = _CaptureStage.permissionRequired;
        _permanentlyDenied = perm.permanentlyDenied;
        _statusMessage = perm.message ??
            'Explicit camera permission is required before previewing or recording.';
      });
      return;
    }

    if (_audioEnabled && !perm.microphoneGranted) {
      setState(() {
        _audioEnabled = false;
        _statusMessage = perm.message ??
            'Microphone permission not granted — recording switched to silent video mode.';
      });
    }

    try {
      setState(() => _stage = _CaptureStage.ready);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await VideoCaptureService.bridge.initializeCamera();
    } catch (e) {
      if (mounted) {
        setState(() {
          _stage = _CaptureStage.unavailable;
          _statusMessage = 'Could not start front camera preview: $e';
        });
      }
    }
  }

  Future<void> _startRecording() async {
    if (_stage != _CaptureStage.ready) return;

    if (_audioEnabled) {
      final perm = await VideoCaptureService.bridge.requestPermissions(
        requireMicrophone: true,
      );
      if (!mounted) return;
      if (!perm.microphoneGranted) {
        setState(() {
          _audioEnabled = false;
          _statusMessage =
              'Microphone permission declined. Tap Record again for silent video, or grant mic access in Settings.';
        });
        return;
      }
    }

    try {
      await VideoCaptureService.bridge.startRecording(
        enableAudio: _audioEnabled,
      );
      if (!mounted) return;
      _recordTimer?.cancel();
      setState(() {
        _stage = _CaptureStage.recording;
        _elapsedSeconds = 0;
        _statusMessage = null;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _stage == _CaptureStage.recording) {
          setState(() => _elapsedSeconds++);
        }
      });

      if (_transcriptionConsent && _audioEnabled) {
        _startConsentedSpeechCapture();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Unable to start recording: $e';
          _stage = _CaptureStage.ready;
        });
      }
    }
  }

  Future<void> _startConsentedSpeechCapture() async {
    final voice = ref.read(voiceServiceProvider);
    final lang = ref.read(mindyChatProvider).selectedLanguage;
    final ok = await voice.initializeSpeech();
    if (!ok || !mounted || _stage != _CaptureStage.recording) return;
    setState(() => _isTranscribingLive = true);
    await voice.startListening(
      language: lang,
      onResult: (words) {
        if (mounted && words.trim().isNotEmpty) {
          _transcriptController.text = words.trim();
        }
      },
      onStopped: () {
        if (mounted) setState(() => _isTranscribingLive = false);
      },
    );
  }

  Future<void> _stopRecording() async {
    if (_stage != _CaptureStage.recording) return;
    _recordTimer?.cancel();
    if (_isTranscribingLive) {
      await ref.read(voiceServiceProvider).stopListening();
      _isTranscribingLive = false;
    }

    try {
      final clip = await VideoCaptureService.bridge.stopRecording();
      if (!mounted) return;
      setState(() {
        _tempClipPath = clip.filePath;
        _clipDurationSeconds =
            clip.durationSeconds > 0 ? clip.durationSeconds : _elapsedSeconds;
        _stage = _CaptureStage.review;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _stage = _CaptureStage.ready;
          _statusMessage = 'Could not finish recording: $e';
        });
      }
    }
  }

  Future<void> _retake() async {
    final oldPath = _tempClipPath;
    _tempClipPath = null;
    await VideoCaptureService.bridge.discardTempFile(oldPath);
    if (!mounted) return;
    setState(() {
      _elapsedSeconds = 0;
      _clipDurationSeconds = 0;
      _stage = _CaptureStage.ready;
    });
    await VideoCaptureService.bridge.initializeCamera();
  }

  Future<void> _cancelAndExit() async {
    _recordTimer?.cancel();
    if (_stage == _CaptureStage.recording) {
      try {
        final clip = await VideoCaptureService.bridge.stopRecording();
        await VideoCaptureService.bridge.discardTempFile(clip.filePath);
      } catch (_) {}
    }
    await _cleanupUnsavedSession();
    if (mounted) context.pop();
  }

  Future<void> _saveVideoCheckin() async {
    final clipPath = _tempClipPath;
    if (clipPath == null || clipPath.isEmpty) return;

    setState(() {
      _stage = _CaptureStage.saving;
      _statusMessage = null;
    });

    try {
      final saved = await ref
          .read(videoCheckinsProvider.notifier)
          .saveVideoCheckin(
            tempVideoPath: clipPath,
            durationSeconds:
                _clipDurationSeconds > 0 ? _clipDurationSeconds : 1,
            audioEnabled: _audioEnabled,
            writtenReflection: _reflectionController.text,
            mood: _selectedMood,
            stressLevel: _stressLevel,
            tags: _selectedTags,
            transcriptionConsent: _transcriptionConsent,
            speechTranscription:
                _transcriptionConsent ? _transcriptController.text : null,
            allowInsightAndMindyUse: _allowInsightAndMindyUse,
          );
      _tempClipPath = null; // Moved/managed by repository now
      await VideoCaptureService.bridge.disposeCamera();

      if (!mounted) return;
      FocusScope.of(context).unfocus();
      final messenger = ScaffoldMessenger.of(context);
      context.pushReplacement('/video-history');
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Video Check-in saved (${saved.formattedDuration}) • ${saved.uploadStatus.label}',
          ),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _stage = _CaptureStage.review;
          _statusMessage = 'Could not save video check-in: $e';
        });
      }
    }
  }

  String _formatSeconds(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;
    final canPopDirect =
        _stage != _CaptureStage.recording && _stage != _CaptureStage.saving;

    return PopScope(
      canPop: canPopDirect,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && _stage != _CaptureStage.saving) {
          await _cancelAndExit();
        }
      },
      child: Scaffold(
        backgroundColor: p.canvasMid,
        appBar: AppBar(
          backgroundColor: p.canvasMid,
          surfaceTintColor: Colors.transparent,
          title: const Text('Video Check-in'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: _stage == _CaptureStage.saving ? null : _cancelAndExit,
          ),
          actions: [
            TextButton.icon(
              onPressed: _stage == _CaptureStage.saving
                  ? null
                  : () => context.push('/video-history'),
              icon: Icon(Icons.video_library_outlined, size: 18, color: p.accentBlue),
              label: const Text('History'),
            ),
          ],
        ),
        body: IcyNeumorphicBackdrop(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                // Honest journaling & privacy framing
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primary.withOpacity(0.24),
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lock_outline_rounded,
                          size: 18, color: AppColors.primary),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Private wellness journal: recordings stay under your personal account only and are never uploaded until you tap Save. MindTwin never reads emotions or medical conditions from your face.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (_statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppColors.warningOrange.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.warningOrange.withOpacity(0.45),
                      ),
                    ),
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark
                            ? const Color(0xFFFDE68A)
                            : const Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],

                if (_stage == _CaptureStage.preparing) ...[
                  _buildPreviewContainer(
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: AppColors.primary),
                          SizedBox(height: 12),
                          Text(
                            'Preparing front camera...',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else if (_stage == _CaptureStage.permissionRequired) ...[
                  _buildPermissionCard(isDark),
                ] else if (_stage == _CaptureStage.unavailable) ...[
                  _buildUnavailableCard(isDark),
                ] else if (_stage == _CaptureStage.ready ||
                    _stage == _CaptureStage.recording) ...[
                  _buildLiveCameraArea(isDark),
                ] else if (_stage == _CaptureStage.review ||
                    _stage == _CaptureStage.saving) ...[
                  _buildReviewAndMetadataForm(isDark),
                ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewContainer({required Widget child}) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: AspectRatio(
          aspectRatio: 3 / 4,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF141522),
              borderRadius: BorderRadius.circular(22),
            ),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildPermissionCard(bool isDark) {
    return WellnessCard(
      key: const Key('video_permission_card'),
      child: Column(
        children: [
          const Icon(Icons.camera_front_rounded,
              size: 46, color: AppColors.primary),
          const SizedBox(height: 12),
          Text(
            'Camera Permission Required',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _statusMessage ??
                'Please allow front camera access to record a private check-in.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _cancelAndExit,
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: _permanentlyDenied
                      ? openAppSettings
                      : _prepareCameraSession,
                  child: Text(
                    _permanentlyDenied ? 'Open Settings' : 'Grant Access',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUnavailableCard(bool isDark) {
    return WellnessCard(
      key: const Key('video_unavailable_card'),
      child: Column(
        children: [
          const Icon(Icons.videocam_off_rounded,
              size: 46, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            'Front Camera Unavailable',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _statusMessage ??
                'No accessible front camera was found on this device.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.pushReplacement('/mood-checkin'),
                  child: const Text('Use Mood Check-in'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: _prepareCameraSession,
                  child: const Text('Retry Camera'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('unavailable_view_recordings_btn'),
              onPressed: () => context.push('/video-history'),
              icon: const Icon(Icons.video_library_outlined, size: 18),
              label: const Text('View Saved Recordings'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveCameraArea(bool isDark) {
    final isRecording = _stage == _CaptureStage.recording;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPreviewContainer(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                const AndroidView(
                  viewType: 'com.mindtwin.ai/front_camera_preview',
                )
              else
                const Center(
                  child: Text(
                    'Front Camera Preview',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              Positioned(
                top: 14,
                left: 14,
                right: 14,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        key: const Key('video_duration_badge'),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isRecording
                              ? AppColors.errorRed.withOpacity(0.9)
                              : Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isRecording
                                  ? Icons.fiber_manual_record_rounded
                                  : Icons.camera_front_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                isRecording
                                    ? 'REC ${_formatSeconds(_elapsedSeconds)}'
                                    : 'Front Camera Ready',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        _audioEnabled
                            ? Icons.mic_rounded
                            : Icons.mic_off_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (!isRecording)
          WellnessCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Record Microphone Audio',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Turn off to capture a silent visual reflection.',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: _audioEnabled,
                  onChanged: (v) => setState(() {
                    _audioEnabled = v;
                    if (!v) _transcriptionConsent = false;
                  }),
                ),
                const Divider(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Consent to Speech Transcription',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Optional: convert your spoken words to editable text.',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: _transcriptionConsent,
                  onChanged: _audioEnabled
                      ? (v) => setState(() => _transcriptionConsent = v)
                      : null,
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _cancelAndExit,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                key: Key(isRecording
                    ? 'video_stop_btn'
                    : 'video_start_record_btn'),
                onPressed: isRecording ? _stopRecording : _startRecording,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isRecording ? AppColors.errorRed : AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(
                  isRecording
                      ? Icons.stop_rounded
                      : Icons.fiber_manual_record_rounded,
                ),
                label: Text(
                  isRecording ? 'Stop Recording' : 'Start Recording',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReviewAndMetadataForm(bool isDark) {
    final isSaving = _stage == _CaptureStage.saving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VideoPlayerBox(
          localFilePath: _tempClipPath,
          audioEnabled: _audioEnabled,
          height: 230,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Duration: ${_formatSeconds(_clipDurationSeconds)} • Not saved yet',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('video_retake_btn'),
              onPressed: isSaving ? null : _retake,
              icon: const Icon(Icons.replay_rounded, size: 17),
              label: const Text('Retake'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        WellnessCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Self-Reported Mood (Optional)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _moodOptions.map((m) {
                  final selected = _selectedMood == m;
                  return ChoiceChip(
                    label: Text(m),
                    selected: selected,
                    onSelected: isSaving
                        ? null
                        : (v) => setState(() => _selectedMood = v ? m : null),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Self-Reported Stress (Optional)',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  if (_stressLevel != null)
                    TextButton(
                      onPressed: isSaving
                          ? null
                          : () => setState(() => _stressLevel = null),
                      child: const Text('Clear'),
                    ),
                ],
              ),
              // Keep Slider semantics stable when saving overlaps route exit.
              IgnorePointer(
                ignoring: isSaving,
                child: Slider(
                  value: (_stressLevel ?? 5).toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  label: _stressLevel?.toString() ?? 'Tap to set',
                  onChanged: (v) {
                    if (!isSaving) setState(() => _stressLevel = v.round());
                  },
                ),
              ),
              Text(
                _stressLevel != null
                    ? 'Selected stress level: $_stressLevel / 10'
                    : 'Leave untouched to skip stress rating.',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Tags (Optional)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _tagOptions.map((tag) {
                  final selected = _selectedTags.contains(tag);
                  return FilterChip(
                    label: Text(tag),
                    selected: selected,
                    onSelected: isSaving
                        ? null
                        : (v) => setState(() {
                              if (v) {
                                _selectedTags.add(tag);
                              } else {
                                _selectedTags.remove(tag);
                              }
                            }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              CustomTextField(
                controller: _reflectionController,
                label: 'Written Reflection (Optional)',
                hint: 'Add any thoughts or context you want to remember...',
                maxLines: 3,
              ),
              if (_transcriptionConsent) ...[
                const SizedBox(height: 12),
                CustomTextField(
                  controller: _transcriptController,
                  label: 'Consented Speech Transcript (Editable)',
                  hint: 'Optional speech notes captured during recording...',
                  maxLines: 3,
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Include Permitted Notes in Insights & Mindy',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Raw video is never sent to AI — only self-reports & consented text.',
                  style: TextStyle(fontSize: 11),
                ),
                value: _allowInsightAndMindyUse,
                onChanged: isSaving
                    ? null
                    : (v) => setState(() => _allowInsightAndMindyUse = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: isSaving ? null : _cancelAndExit,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: CustomButton(
                key: const Key('video_save_btn'),
                text: isSaving ? 'Saving Privately...' : 'Save Check-in',
                isLoading: isSaving,
                onPressed: isSaving ? null : _saveVideoCheckin,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}
