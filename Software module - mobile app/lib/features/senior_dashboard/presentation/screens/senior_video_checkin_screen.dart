import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../providers/app_providers.dart';
import '../../../../services/media/video_capture_service.dart';
import '../theme/senior_colors.dart';
import '../theme/senior_text_styles.dart';
import '../widgets/senior_widgets.dart';

enum _SeniorVideoStage {
  intro,
  permission,
  unavailable,
  ready,
  recording,
  processing,
  result,
}

class SeniorVideoCheckinScreen extends ConsumerStatefulWidget {
  const SeniorVideoCheckinScreen({super.key});

  @override
  ConsumerState<SeniorVideoCheckinScreen> createState() =>
      _SeniorVideoCheckinScreenState();
}

class _SeniorVideoCheckinScreenState
    extends ConsumerState<SeniorVideoCheckinScreen> {
  _SeniorVideoStage _stage = _SeniorVideoStage.intro;
  String? _statusMessage;
  String? _clipPath;
  int _elapsed = 0;
  Timer? _timer;
  String _selectedMood = 'Peaceful';
  bool _saving = false;

  @override
  void dispose() {
    _timer?.cancel();
    if (_clipPath != null) {
      VideoCaptureService.bridge.discardTempFile(_clipPath!);
    }
    VideoCaptureService.bridge.disposeCamera();
    super.dispose();
  }

  Future<void> _prepareCamera() async {
    setState(() {
      _statusMessage = null;
      _stage = _SeniorVideoStage.processing;
    });
    if (!kIsWeb) {
      final perm = await Permission.camera.request();
      if (!mounted) return;
      if (!perm.isGranted) {
        setState(() {
          _stage = _SeniorVideoStage.permission;
          _statusMessage =
              'Camera permission is needed. You can always use Manual Mood Check-in instead.';
        });
        return;
      }
    }
    final avail = await VideoCaptureService.bridge.checkAvailability();
    if (!mounted) return;
    if (!avail.available) {
      setState(() {
        _stage = _SeniorVideoStage.unavailable;
        _statusMessage = avail.message ??
            'Camera is not available on this device/browser.';
      });
      return;
    }
    try {
      await VideoCaptureService.bridge.initializeCamera();
      if (mounted) setState(() => _stage = _SeniorVideoStage.ready);
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = _SeniorVideoStage.unavailable;
          _statusMessage = 'Camera preview is unavailable right now.';
        });
      }
    }
  }

  Future<void> _startRecording() async {
    try {
      await VideoCaptureService.bridge.startRecording(enableAudio: true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = _SeniorVideoStage.unavailable;
          _statusMessage = 'Could not start video recording.';
        });
      }
      return;
    }
    setState(() {
      _elapsed = 0;
      _stage = _SeniorVideoStage.recording;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed++);
      if (_elapsed >= 30) _stopRecording();
    });
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    setState(() => _stage = _SeniorVideoStage.processing);
    final clip = await VideoCaptureService.bridge.stopRecording();
    if (!mounted) return;
    setState(() {
      _clipPath = clip.filePath;
      _stage = _SeniorVideoStage.result;
    });
  }

  Future<void> _saveReflection() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(moodEntriesProvider.notifier).addMood(
            mood: _selectedMood,
            stressLevel: 4,
            notes: 'Senior Video Check-in (${_elapsed}s)',
            tags: [_selectedMood, 'senior_video_checkin'],
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Video check-in saved!')),
        );
        context.go('/home');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SeniorAppBar(title: 'Video Check-in'),
                  const SizedBox(height: 18),
                  _buildBody(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_stage) {
      case _SeniorVideoStage.intro:
        return SeniorClayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.videocam_rounded,
                size: 52,
                color: SeniorColors.primaryOrange,
              ),
              const SizedBox(height: 12),
              Text(
                'Quick Morning Video Hello',
                textAlign: TextAlign.center,
                style: SeniorTextStyles.heading(21),
              ),
              const SizedBox(height: 8),
              Text(
                'Your video stays private. MindTwin never invents emotion predictions — you confirm how you feel.',
                textAlign: TextAlign.center,
                style: SeniorTextStyles.body(15),
              ),
              const SizedBox(height: 18),
              SeniorPrimaryButton(
                label: 'Open Camera',
                icon: Icons.videocam_rounded,
                onPressed: _prepareCamera,
              ),
              const SizedBox(height: 10),
              SeniorPrimaryButton(
                label: 'Use Manual Mood Check-in',
                outlined: true,
                onPressed: () => context.pushReplacement('/mood-checkin'),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => context.push('/video-history'),
                child: Text(
                  'View Video History',
                  style: SeniorTextStyles.label(14.5),
                ),
              ),
            ],
          ),
        );

      case _SeniorVideoStage.permission:
      case _SeniorVideoStage.unavailable:
        return SeniorClayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.videocam_off_rounded,
                size: 48,
                color: SeniorColors.darkOrange,
              ),
              const SizedBox(height: 12),
              Text(
                _stage == _SeniorVideoStage.permission
                    ? 'Camera Permission Required'
                    : 'Camera Unavailable',
                textAlign: TextAlign.center,
                style: SeniorTextStyles.title(19),
              ),
              const SizedBox(height: 8),
              Text(
                _statusMessage ??
                    'You can complete a gentle Mood Check-in without a camera.',
                textAlign: TextAlign.center,
                style: SeniorTextStyles.body(15),
              ),
              const SizedBox(height: 16),
              SeniorPrimaryButton(
                label: 'Switch to Manual Check-in',
                onPressed: () => context.pushReplacement('/mood-checkin'),
              ),
              const SizedBox(height: 10),
              SeniorPrimaryButton(
                label: 'Try Camera Again',
                outlined: true,
                onPressed: _prepareCamera,
              ),
            ],
          ),
        );

      case _SeniorVideoStage.ready:
      case _SeniorVideoStage.recording:
        return SeniorClayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 220,
                decoration: BoxDecoration(
                  color: SeniorColors.lightOrangeSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: SeniorColors.secondaryBorder),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _stage == _SeniorVideoStage.recording
                          ? Icons.fiber_manual_record_rounded
                          : Icons.videocam_rounded,
                      size: 48,
                      color: SeniorColors.primaryOrange,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _stage == _SeniorVideoStage.recording
                          ? 'Recording... ${_elapsed}s / 30s'
                          : 'Camera Ready',
                      style: SeniorTextStyles.title(17),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SeniorPrimaryButton(
                label: _stage == _SeniorVideoStage.recording
                    ? 'Stop & Review'
                    : 'Start Recording',
                icon: _stage == _SeniorVideoStage.recording
                    ? Icons.stop_rounded
                    : Icons.fiber_manual_record_rounded,
                onPressed: _stage == _SeniorVideoStage.recording
                    ? _stopRecording
                    : _startRecording,
              ),
            ],
          ),
        );

      case _SeniorVideoStage.processing:
        return const SeniorLoadingState(message: 'Preparing video check-in...');

      case _SeniorVideoStage.result:
        return SeniorClayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Video Recorded (${_elapsed}s)',
                  style: SeniorTextStyles.title(19)),
              const SizedBox(height: 8),
              Text('How are you feeling?', style: SeniorTextStyles.body(15)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['Peaceful', 'Happy', 'Grateful', 'Tired', 'Sad']
                    .map((m) {
                  final sel = _selectedMood == m;
                  return ChoiceChip(
                    label: Text(m),
                    selected: sel,
                    selectedColor: SeniorColors.primaryOrange,
                    backgroundColor: SeniorColors.lightOrangeSurface,
                    labelStyle: SeniorTextStyles.label(
                      14,
                      color: sel ? Colors.white : SeniorColors.primaryText,
                    ),
                    onSelected: (_) => setState(() => _selectedMood = m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              SeniorPrimaryButton(
                label: _saving ? 'Saving...' : 'Save Check-in',
                onPressed: _saving ? null : _saveReflection,
              ),
            ],
          ),
        );
    }
  }
}
