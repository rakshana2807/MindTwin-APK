import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/app_providers.dart';
import 'digital_garden_screen.dart';

/// Debug-only Web preview wrapper that mounts the actual [DigitalGardenScreen]
/// in an isolated preview user scope and injects real 5-check-in test data
/// through [MoodController.addMood] to verify automatic flower adaptation.
class DebugGardenWebPreview extends StatelessWidget {
  const DebugGardenWebPreview({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode || !kIsWeb) {
      return const DigitalGardenScreen();
    }
    return ProviderScope(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => 'debug_garden_preview_uid'),
      ],
      child: const _DebugGardenWebPreviewBody(),
    );
  }
}

class _DebugGardenWebPreviewBody extends ConsumerStatefulWidget {
  const _DebugGardenWebPreviewBody();

  @override
  ConsumerState<_DebugGardenWebPreviewBody> createState() =>
      _DebugGardenWebPreviewBodyState();
}

class _DebugGardenWebPreviewBodyState
    extends ConsumerState<_DebugGardenWebPreviewBody> {
  bool _applying = false;
  String _lastInjected = 'Default (no check-ins yet)';

  Future<void> _injectFiveCheckIns({
    required String label,
    required int positive,
    required int negative,
  }) async {
    if (_applying) return;
    setState(() {
      _applying = true;
      _lastInjected = 'Applying $label...';
    });
    try {
      final ctrl = ref.read(moodEntriesProvider.notifier);
      // Add oldest first so the 5 most recent entries match exact counts.
      for (int i = 0; i < negative; i++) {
        await ctrl.addMood(
          mood: i.isEven ? 'Stressed' : 'Sad',
          intensity: 2,
          stressLevel: 9,
          notes: 'Debug preview negative check-in',
        );
      }
      for (int i = 0; i < positive; i++) {
        await ctrl.addMood(
          mood: i.isEven ? 'Happy' : 'Calm',
          intensity: 8,
          stressLevel: 2,
          notes: 'Debug preview positive check-in',
        );
      }
      if (mounted) {
        setState(() {
          _lastInjected = '$label ($positive pos, $negative neg)';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _applying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final garden = ref.watch(gardenStateProvider).valueOrNull;
    return Scaffold(
      body: Column(
        children: [
          Material(
            color: const Color(0xFF0F172A),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'DEBUG WEB PREVIEW (5 Check-ins -> Auto State):',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: _applying
                          ? null
                          : () => _injectFiveCheckIns(
                                label: '5 Positive',
                                positive: 5,
                                negative: 0,
                              ),
                      child: const Text('5 Positive'),
                    ),
                    FilledButton.tonal(
                      onPressed: _applying
                          ? null
                          : () => _injectFiveCheckIns(
                                label: '3 Pos + 2 Neg',
                                positive: 3,
                                negative: 2,
                              ),
                      child: const Text('3 Pos + 2 Neg'),
                    ),
                    FilledButton.tonal(
                      onPressed: _applying
                          ? null
                          : () => _injectFiveCheckIns(
                                label: '2 Pos + 3 Neg',
                                positive: 2,
                                negative: 3,
                              ),
                      child: const Text('2 Pos + 3 Neg'),
                    ),
                    FilledButton.tonal(
                      onPressed: _applying
                          ? null
                          : () => _injectFiveCheckIns(
                                label: '5 Negative',
                                positive: 0,
                                negative: 5,
                              ),
                      child: const Text('4–5 Negative'),
                    ),
                    Text(
                      'Active: ${garden?.wellbeingState.name ?? 'loading'} '
                      '(vitality: ${garden?.flowerVitality.toStringAsFixed(2) ?? '-'}) '
                      '| $_lastInjected',
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Expanded(child: DigitalGardenScreen()),
        ],
      ),
    );
  }
}
