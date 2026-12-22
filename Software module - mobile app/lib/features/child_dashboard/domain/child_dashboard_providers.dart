import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../providers/app_providers.dart';
import '../../authentication/domain/age_category.dart';

/// Canonical age category derived strictly from the authenticated user's
/// verified date of birth (cannot be bypassed by local UI toggles).
final userAgeCategoryProvider = Provider<AgeCategory>((ref) {
  final user = ref.watch(currentUserProvider);
  return resolveAgeCategory(user);
});

/// True only when the user's verified age falls in the Child bracket (6..14).
final isChildDashboardActiveProvider = Provider<bool>((ref) {
  return ref.watch(userAgeCategoryProvider) == AgeCategory.child;
});

/// True only when the user's verified age falls in the Senior bracket (46+).
final isSeniorDashboardActiveProvider = Provider<bool>((ref) {
  return ref.watch(userAgeCategoryProvider) == AgeCategory.senior;
});

class ChildPreferencesState {
  final bool playfulSounds;
  final bool mindyVoiceAutoRead;
  final bool highContrastLabels;

  const ChildPreferencesState({
    this.playfulSounds = true,
    this.mindyVoiceAutoRead = true,
    this.highContrastLabels = false,
  });

  ChildPreferencesState copyWith({
    bool? playfulSounds,
    bool? mindyVoiceAutoRead,
    bool? highContrastLabels,
  }) {
    return ChildPreferencesState(
      playfulSounds: playfulSounds ?? this.playfulSounds,
      mindyVoiceAutoRead: mindyVoiceAutoRead ?? this.mindyVoiceAutoRead,
      highContrastLabels: highContrastLabels ?? this.highContrastLabels,
    );
  }
}

final childPreferencesProvider =
    StateNotifierProvider<ChildPreferencesNotifier, ChildPreferencesState>(
        (ref) {
  final userId = ref.watch(currentUserIdProvider);
  return ChildPreferencesNotifier(userId: userId);
});

class ChildPreferencesNotifier extends StateNotifier<ChildPreferencesState> {
  final String userId;

  ChildPreferencesNotifier({required this.userId})
      : super(const ChildPreferencesState()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      state = ChildPreferencesState(
        playfulSounds: prefs.getBool('child_sounds_$userId') ?? true,
        mindyVoiceAutoRead: prefs.getBool('child_voice_$userId') ?? true,
        highContrastLabels: prefs.getBool('child_contrast_$userId') ?? false,
      );
    } catch (_) {}
  }

  Future<void> toggleSounds() async {
    final next = !state.playfulSounds;
    state = state.copyWith(playfulSounds: next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('child_sounds_$userId', next);
    } catch (_) {}
  }

  Future<void> toggleVoice() async {
    final next = !state.mindyVoiceAutoRead;
    state = state.copyWith(mindyVoiceAutoRead: next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('child_voice_$userId', next);
    } catch (_) {}
  }

  Future<void> toggleHighContrast() async {
    final next = !state.highContrastLabels;
    state = state.copyWith(highContrastLabels: next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('child_contrast_$userId', next);
    } catch (_) {}
  }
}
