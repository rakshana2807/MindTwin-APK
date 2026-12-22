import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../providers/app_providers.dart';
import '../../../../services/media/video_capture_service.dart';
import '../theme/child_clay_theme.dart';

enum _ChildVideoStage {
  intro,
  permission,
  unavailable,
  ready,
  recording,
  processing,
  result,
}

class ChildVideoCheckinScreen extends ConsumerStatefulWidget {
  const ChildVideoCheckinScreen({super.key});

  @override
  ConsumerState<ChildVideoCheckinScreen> createState() =>
      _ChildVideoCheckinScreenState();
}

class _ChildVideoCheckinScreenState
    extends ConsumerState<ChildVideoCheckinScreen> {
  _ChildVideoStage _stage = _ChildVideoStage.intro;
  String? _statusMessage;
  String? _tempClipPath;
  int _elapsedSeconds = 0;
  Timer? _timer;
  bool _guardianConsentChecked = true;
  String _selectedMood = 'Calm';
  bool _saving = false;

  @override
  void dispose() {
    _timer?.cancel();
    if (_tempClipPath != null) {
      VideoCaptureService.bridge.discardTempFile(_tempClipPath!);
    }
    VideoCaptureService.bridge.disposeCamera();
    super.dispose();
  }

  Future<void> _requestCameraAndPrepare() async {
    if (!_guardianConsentChecked) {
      setState(() {
        _statusMessage = 'Please confirm parent/guardian permission first.';
      });
      return;
    }
    setState(() {
      _statusMessage = null;
      _stage = _ChildVideoStage.processing;
    });

    if (!kIsWeb) {
      final camStatus = await Permission.camera.request();
      if (!mounted) return;
      if (!camStatus.isGranted) {
        setState(() {
          _stage = _ChildVideoStage.permission;
          _statusMessage =
              'Camera permission is needed for video check-in, or you can use Manual Check-in.';
        });
        return;
      }
    }

    final availability = await VideoCaptureService.bridge.checkAvailability();
    if (!mounted) return;
    if (!availability.available) {
      setState(() {
        _stage = _ChildVideoStage.unavailable;
        _statusMessage = availability.message ??
            'Camera preview is not available on this device/browser.';
      });
      return;
    }

    try {
      await VideoCaptureService.bridge.initializeCamera();
      if (!mounted) return;
      setState(() => _stage = _ChildVideoStage.ready);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _ChildVideoStage.unavailable;
        _statusMessage =
            'Camera preview is not available on this device/browser.';
      });
    }
  }

  Future<void> _startRecording() async {
    try {
      await VideoCaptureService.bridge.startRecording(enableAudio: true);
      if (!mounted) return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _ChildVideoStage.unavailable;
        _statusMessage = 'Could not start recording on this device.';
      });
      return;
    }
    setState(() {
      _elapsedSeconds = 0;
      _stage = _ChildVideoStage.recording;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _elapsedSeconds++);
      if (_elapsedSeconds >= 30) {
        _stopRecording();
      }
    });
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    setState(() => _stage = _ChildVideoStage.processing);
    final clip = await VideoCaptureService.bridge.stopRecording();
    if (!mounted) return;
    setState(() {
      _tempClipPath = clip.filePath;
      _stage = _ChildVideoStage.result;
    });
  }

  Future<void> _saveVideoReflection() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(moodEntriesProvider.notifier).addMood(
            mood: _selectedMood,
            stressLevel: 4,
            notes: 'Child Video Check-in (${_elapsedSeconds}s clip)',
            tags: [_selectedMood, 'video_checkin'],
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Video check-in saved! (+10 Star Dust)'),
          backgroundColor: ChildClayColors.primaryCta,
        ),
      );
      context.go('/home');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _statusMessage = 'Could not save check-in. Try Manual Check-in.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ChildClayIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back',
                        onTap: () => context.pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Video Mood Check-in',
                          style: ChildClayText.title(20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _buildStageBody(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStageBody() {
    switch (_stage) {
      case _ChildVideoStage.intro:
        return ChildClayCard(
          backgroundColor: ChildClayColors.deepPurple,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: ChildAssetAvatar(
                  assetPath: 'assets/child/video_hero.png',
                  size: 100,
                  borderRadius: 28,
                  borderColor: ChildClayColors.neonPink,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Share a Short Video Hello!',
                textAlign: TextAlign.center,
                style: ChildClayText.title(19),
              ),
              const SizedBox(height: 8),
              Text(
                'Your video stays private on your device. No fake emotion guesses — you always choose how you feel.',
                textAlign: TextAlign.center,
                style: ChildClayText.body(13.5),
              ),
              const SizedBox(height: 12),
              Material(
                type: MaterialType.transparency,
                child: CheckboxListTile(
                  value: _guardianConsentChecked,
                  activeColor: ChildClayColors.cyanAccent,
                  onChanged: (v) =>
                      setState(() => _guardianConsentChecked = v ?? false),
                  title: Text(
                    'Parent / guardian is okay with camera check-in',
                    style: ChildClayText.label(13),
                  ),
                ),
              ),
              if (_statusMessage != null) ...[
                Text(
                  _statusMessage!,
                  style:
                      ChildClayText.label(12.5, color: ChildClayColors.neonPink),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              ChildClayButton(
                label: 'Open Camera',
                icon: Icons.videocam_rounded,
                onPressed: _requestCameraAndPrepare,
              ),
              const SizedBox(height: 10),
              ChildClayButton(
                label: 'Use Manual Check-in Instead',
                primary: false,
                onPressed: () => context.pushReplacement('/mood-checkin'),
              ),
            ],
          ),
        );

      case _ChildVideoStage.permission:
      case _ChildVideoStage.unavailable:
        return ChildClayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.videocam_off_rounded,
                size: 48,
                color: ChildClayColors.neonPink,
              ),
              const SizedBox(height: 12),
              Text(
                _stage == _ChildVideoStage.permission
                    ? 'Camera Permission Needed'
                    : 'Camera Not Available Here',
                textAlign: TextAlign.center,
                style: ChildClayText.title(18),
              ),
              const SizedBox(height: 8),
              Text(
                _statusMessage ??
                    'You can still do a fun Mood Check-in without a camera!',
                textAlign: TextAlign.center,
                style: ChildClayText.body(13.5),
              ),
              const SizedBox(height: 16),
              ChildClayButton(
                label: 'Switch to Manual Check-in',
                icon: Icons.mood_rounded,
                onPressed: () => context.pushReplacement('/mood-checkin'),
              ),
              const SizedBox(height: 10),
              ChildClayButton(
                label: 'Try Camera Again',
                primary: false,
                onPressed: _requestCameraAndPrepare,
              ),
            ],
          ),
        );

      case _ChildVideoStage.ready:
      case _ChildVideoStage.recording:
        return ChildClayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  height: 220,
                  color: ChildClayColors.secondaryBg,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _stage == _ChildVideoStage.recording
                            ? Icons.fiber_manual_record_rounded
                            : Icons.videocam_rounded,
                        size: 48,
                        color: _stage == _ChildVideoStage.recording
                            ? ChildClayColors.neonPink
                            : ChildClayColors.cyanAccent,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _stage == _ChildVideoStage.recording
                            ? 'Recording Video Check-in...'
                            : 'Camera Ready',
                        style: ChildClayText.title(16),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (_stage == _ChildVideoStage.recording)
                Text(
                  'Recording... ${_elapsedSeconds}s / 30s',
                  textAlign: TextAlign.center,
                  style: ChildClayText.title(16),
                ),
              const SizedBox(height: 12),
              ChildClayButton(
                label: _stage == _ChildVideoStage.recording
                    ? 'Stop & Review'
                    : 'Start Recording',
                icon: _stage == _ChildVideoStage.recording
                    ? Icons.stop_rounded
                    : Icons.fiber_manual_record_rounded,
                onPressed: _stage == _ChildVideoStage.recording
                    ? _stopRecording
                    : _startRecording,
              ),
            ],
          ),
        );

      case _ChildVideoStage.processing:
        return ChildClayCard(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              const CircularProgressIndicator(color: ChildClayColors.cyanAccent),
              const SizedBox(height: 14),
              Text('Preparing...', style: ChildClayText.body(15)),
            ],
          ),
        );

      case _ChildVideoStage.result:
        return ChildClayCard(
          backgroundColor: ChildClayColors.deepPurple,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Video Recorded! (${_elapsedSeconds}s)',
                  style: ChildClayText.title(18)),
              const SizedBox(height: 8),
              Text(
                'Pick the feeling that matches your video:',
                style: ChildClayText.body(13.5),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['Happy', 'Calm', 'Okay', 'Sad', 'Worried'].map((m) {
                  final sel = _selectedMood == m;
                  return ChoiceChip(
                    label: Text(m),
                    selected: sel,
                    selectedColor: ChildClayColors.primaryCta,
                    backgroundColor: ChildClayColors.cardBg,
                    labelStyle: TextStyle(
                      color: sel ? Colors.white : ChildClayColors.lavenderText,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setState(() => _selectedMood = m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              ChildClayButton(
                label: _saving ? 'Saving...' : 'Save Video Check-in',
                icon: Icons.check_rounded,
                onPressed: _saving ? null : _saveVideoReflection,
              ),
            ],
          ),
        );
    }
  }
}
