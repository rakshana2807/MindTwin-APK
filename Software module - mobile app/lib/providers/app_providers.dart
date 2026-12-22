import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../core/errors/failures.dart';
import '../features/activities/domain/activity_models.dart';
import '../features/activities/domain/cloud_drawing_model.dart';
import '../features/activities/domain/game_progress_model.dart';
import '../features/activities/domain/journal_entry_model.dart';
import '../features/activities/domain/reframe_entry_model.dart';
import '../features/authentication/domain/user_model.dart';
import '../features/digital_twin/domain/digital_twin_model.dart';
import '../features/gamification/domain/gamification_models.dart';
import '../features/garden/domain/garden_models.dart';
import '../features/insights/domain/advanced_wellness_analysis.dart';
import '../features/insights/domain/mood_analytics_summary.dart';
import '../features/insights/domain/wellness_report_model.dart';
import '../features/mindy_chat/domain/chat_message_model.dart';
import '../features/mood_tracking/domain/mood_entry_model.dart';
import '../features/video_checkins/domain/video_checkin_model.dart';
import '../features/wearable/domain/ble_device_model.dart';
import '../features/wearable/domain/sensor_data_model.dart';
import '../repositories/activity_repository.dart';
import '../repositories/garden_repository.dart';
import '../repositories/auth_repository.dart';
import '../repositories/digital_twin_repository.dart';
import '../repositories/insights_repository.dart';
import '../repositories/mindy_chat_repository.dart';
import '../repositories/mood_repository.dart';
import '../repositories/reflection_repository.dart';
import '../repositories/video_checkin_repository.dart';
import '../repositories/wearable_repository.dart';
import '../services/ai/gemini_ai_service.dart';
import '../services/api/api_client.dart';
import '../services/api/fastapi_digital_twin_service.dart';
import '../services/firebase/firebase_config.dart';
import '../services/firebase/firestore_service.dart';
import '../services/notifications/notification_service.dart';
import '../services/voice/voice_service.dart';

// ----------------------------------------------------
// 1. REPOSITORIES & SERVICES
// ----------------------------------------------------
final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());
final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository());
final moodRepositoryProvider = Provider<MoodRepository>((ref) => MoodRepository());
final wearableRepositoryProvider = Provider<WearableRepository>((ref) => WearableRepository());
final digitalTwinRepositoryProvider = Provider<DigitalTwinRepository>(
  (ref) => DigitalTwinRepository(
    fastApiService: FastApiDigitalTwinService(
      apiClient: ref.read(apiClientProvider),
    ),
  ),
);
final mindyChatRepositoryProvider = Provider<MindyChatRepository>(
  (ref) => MindyChatRepository(
    apiClient: ref.read(apiClientProvider),
  ),
);
final insightsRepositoryProvider = Provider<InsightsRepository>((ref) => InsightsRepository());
final voiceServiceProvider = Provider<VoiceService>((ref) => VoiceService());
final gardenRepositoryProvider = Provider<GardenRepository>((ref) => GardenRepository());
final activityRepositoryProvider = Provider<ActivityRepository>((ref) => ActivityRepository());
final videoCheckinRepositoryProvider =
    Provider<VideoCheckinRepository>((ref) => VideoCheckinRepository());
final reflectionRepositoryProvider =
    Provider<ReflectionRepository>((ref) => ReflectionRepository());
final currentUserProvider =
    Provider<UserModel?>((ref) => ref.watch(authStateProvider).valueOrNull);
final currentUserIdProvider = Provider<String>(
    (ref) => ref.watch(authStateProvider).valueOrNull?.id ?? 'default_user');

// ----------------------------------------------------
// 2. THEME & DEMO MODE PROVIDERS
// ----------------------------------------------------
final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.light) {
    _loadTheme();
  }

  void _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool(AppConstants.keyThemeMode) ?? false;
    state = isDark ? ThemeMode.dark : ThemeMode.light;
  }

  void toggleTheme() async {
    final prefs = await SharedPreferences.getInstance();
    if (state == ThemeMode.light) {
      state = ThemeMode.dark;
      await prefs.setBool(AppConstants.keyThemeMode, true);
    } else {
      state = ThemeMode.light;
      await prefs.setBool(AppConstants.keyThemeMode, false);
    }
  }
}

final demoModeProvider = StateNotifierProvider<DemoModeNotifier, bool>((ref) {
  return DemoModeNotifier();
});

class DemoModeNotifier extends StateNotifier<bool> {
  DemoModeNotifier() : super(false) {
    _load();
  }

  void _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      state = prefs.getBool(AppConstants.keyDemoModeEnabled) ?? false;
    }
  }

  Future<void> setDemoMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) state = enabled;
    await prefs.setBool(AppConstants.keyDemoModeEnabled, enabled);
  }

  void toggleDemoMode() async {
    await setDemoMode(!state);
  }
}

final sessionEpochProvider = StateProvider<int>((ref) => 0);

/// Derived directly from the authenticated user's locked profile gender /
/// digitalTwinType so the avatar cannot flip accidentally or change in Settings.
final characterPreferenceProvider =
    Provider<CharacterAppearancePreference>((ref) {
  final user = ref.watch(currentUserProvider);
  return user?.resolvedTwinAppearance ?? CharacterAppearancePreference.neutral;
});

/// Single canonical source of truth for user XP, daily XP, level progression,
/// and daily rewarded activity tracking. Derived exclusively from
/// [gardenStateProvider] (`lifetimeGardenXP`) + [activityHistoryProvider].
final userXpProvider = Provider<UserXpSummary>((ref) {
  final garden = ref.watch(gardenStateProvider).value;
  final activities = ref.watch(activityHistoryProvider).value ?? const [];
  final totalXP = garden?.lifetimeGardenXP ?? 0;
  final dailyXP = garden?.dailyXpToday ?? 0;
  final dailyCount = HealthyRewardPolicy.countTodaySessions(activities);

  return UserXpSummary(
    totalXP: totalXP,
    dailyXP: dailyXP,
    levelInfo: computeLevelInfo(totalXP),
    dailyRewardedActivities:
        dailyCount.clamp(0, HealthyRewardPolicy.dailyRewardedSessionCap),
    dailyRewardedCap: HealthyRewardPolicy.dailyRewardedSessionCap,
  );
});

final cloudSyncErrorProvider = StateProvider<String?>((ref) => null);

// ----------------------------------------------------
// 3. AUTH CONTROLLER
// ----------------------------------------------------
final authStateProvider = StateNotifierProvider<AuthController, AsyncValue<UserModel?>>((ref) {
  return AuthController(
    ref,
    ref.read(authRepositoryProvider),
    ref.read(demoModeProvider.notifier),
  );
});

class AuthController extends StateNotifier<AsyncValue<UserModel?>> {
  final Ref _ref;
  final AuthRepository _repo;
  final DemoModeNotifier _demoNotifier;
  StreamSubscription<UserModel?>? _authSub;
  bool _isTransitioningAuth = false;

  AuthController(this._ref, this._repo, this._demoNotifier)
      : super(const AsyncValue.loading()) {
    _attachFirebaseAuthListener();
    checkCurrentUser();
  }

  void _attachFirebaseAuthListener() {
    if (!FirebaseConfig.isFirebaseConfigured || _authSub != null) return;
    _authSub = _repo.authStateChanges().listen(
      (user) async {
        if (!mounted || _isTransitioningAuth) return;
        try {
          if (user != null) {
            final prevUser = state.valueOrNull;
            final prevId = prevUser?.id;
            if (prevUser != null &&
                prevId == user.id &&
                prevUser.fullName == user.fullName &&
                prevUser.gender == user.gender &&
                prevUser.dateOfBirth == user.dateOfBirth &&
                prevUser.preferredLanguage == user.preferredLanguage) {
              return;
            }
            await _hydrateSessionState(user);
            if (mounted) state = AsyncValue.data(user);
            if (prevId != null && prevId != user.id) {
              _bumpSessionEpoch();
            }
          } else {
            // Never overwrite an active startup error card or explicit Demo Mode session;
            // only react to real sign-outs/revocations from an authenticated Firebase session.
            if (state.hasError ||
                state.valueOrNull == null ||
                state.valueOrNull?.isDemoMode == true) {
              return;
            }
            await _demoNotifier.setDemoMode(false);
            if (mounted) state = const AsyncValue.data(null);
            _bumpSessionEpoch();
          }
        } catch (e) {
          debugPrint('[AuthController] Auth listener sync notice: $e');
        }
      },
      onError: (Object error, StackTrace _) {
        debugPrint('[AuthController] Auth stream notice: $error');
      },
    );
  }

  @visibleForTesting
  void disableAuthListenerForTest() {
    _authSub?.cancel();
    _authSub = null;
  }

  void _bumpSessionEpoch() {
    try {
      _ref.read(sessionEpochProvider.notifier).state++;
    } catch (_) {}
  }

  Future<void> _hydrateSessionState(UserModel user) async {
    await _demoNotifier.setDemoMode(user.isDemoMode);
    _ref.read(cloudSyncErrorProvider.notifier).state =
        FirestoreService.lastCloudError;
    final rawReminders = user.profilePreferences['reminders'];
    if (rawReminders is Map) {
      await NotificationService.restoreUserReminderPreferences(
        Map<String, dynamic>.from(rawReminders),
      );
    }
  }

  Future<void> checkCurrentUser() async {
    _isTransitioningAuth = true;
    if (!state.isLoading && mounted) {
      state = const AsyncValue.loading();
    }
    try {
      if (FirebaseConfig.initializationError != null) {
        if (mounted) {
          state = AsyncValue.error(
            AuthFailure(
              message: FirebaseConfig.initializationError!,
              code: FirebaseConfig.initializationErrorCode ??
                  'firebase-init-failed',
            ),
            StackTrace.current,
          );
        }
        return;
      }

      final user = await _repo.getCurrentUser();
      if (user != null) {
        await FirestoreService.restoreUserWorkspace(user.id);
        await _hydrateSessionState(user);
        if (mounted) state = AsyncValue.data(user);
        _bumpSessionEpoch();
      } else {
        await _demoNotifier.setDemoMode(false);
        if (mounted) state = const AsyncValue.data(null);
      }
    } catch (e, st) {
      final failure = e is AuthFailure
          ? e
          : (FirebaseConfig.isTransientNetworkError(e)
              ? AuthFailure(
                  message:
                      'Temporary network failure while restoring your session. Your local data has been kept. Tap Retry to try again.',
                  code: 'network-unavailable',
                  details: e,
                )
              : e);
      if (mounted) state = AsyncValue.error(failure, st);
    } finally {
      _isTransitioningAuth = false;
    }
  }

  Future<void> retryRestore() async {
    _isTransitioningAuth = true;
    if (mounted) {
      state = const AsyncValue.loading();
    }
    try {
      FirebaseConfig.initializationError = null;
      FirebaseConfig.initializationErrorCode = null;
      FirebaseConfig.isNetworkErrorOnInit = false;
      await FirebaseConfig.initialize();
      _attachFirebaseAuthListener();
    } finally {
      await checkCurrentUser();
    }
  }

  Future<void> acknowledgeErrorToSignIn() async {
    final currentErr = state.error;
    final isInitOrNetworkPause = currentErr is AuthFailure &&
        (currentErr.code == 'firebase-init-failed' ||
            currentErr.code == 'network-unavailable');
    FirebaseConfig.initializationError = null;
    FirebaseConfig.initializationErrorCode = null;
    FirebaseConfig.isNetworkErrorOnInit = false;
    // Preserve local user data and Firebase auth state on transient network
    // or init pauses; only clear explicit session markers if auth itself rejected them.
    if (!isInitOrNetworkPause) {
      try {
        await _repo.logout();
      } catch (_) {}
    }
    await _demoNotifier.setDemoMode(false);
    if (mounted) state = const AsyncValue.data(null);
  }

  Future<void> login(String email, String password) async {
    final prevUser = state.valueOrNull;
    _isTransitioningAuth = true;
    state = const AsyncValue.loading();
    try {
      // Tear down any previous user's active wearable connection before switch.
      try {
        await _ref.read(wearableRepositoryProvider).disconnect();
      } catch (_) {}
      final user = await _repo.login(email: email, password: password);
      await _hydrateSessionState(user);
      if (mounted) state = AsyncValue.data(user);
      _bumpSessionEpoch();
    } catch (e) {
      if (mounted) state = AsyncValue.data(prevUser);
      rethrow;
    } finally {
      _isTransitioningAuth = false;
    }
  }

  Future<void> loginDemo() async {
    _isTransitioningAuth = true;
    state = const AsyncValue.loading();
    try {
      final user = await _repo.loginDemo();
      await _demoNotifier.setDemoMode(true);
      if (mounted) state = AsyncValue.data(user);
      _bumpSessionEpoch();
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
      rethrow;
    } finally {
      _isTransitioningAuth = false;
    }
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    int? age,
    DateTime? dateOfBirth,
    UserGender? gender,
    required String preferredLanguage,
  }) async {
    final prevUser = state.valueOrNull;
    _isTransitioningAuth = true;
    state = const AsyncValue.loading();
    try {
      try {
        await _ref.read(wearableRepositoryProvider).disconnect();
      } catch (_) {}
      final user = await _repo.register(
        fullName: fullName,
        email: email,
        password: password,
        age: age,
        dateOfBirth: dateOfBirth,
        gender: gender,
        preferredLanguage: preferredLanguage,
      );
      await _hydrateSessionState(user);
      if (mounted) state = AsyncValue.data(user);
      _bumpSessionEpoch();
    } catch (e) {
      if (mounted) state = AsyncValue.data(prevUser);
      rethrow;
    } finally {
      _isTransitioningAuth = false;
    }
  }

  Future<void> completeLegacyProfile({
    required DateTime dateOfBirth,
    required UserGender gender,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final completed = await _repo.completeLegacyProfile(
      uid: current.id,
      dateOfBirth: dateOfBirth,
      gender: gender,
    );
    if (mounted) state = AsyncValue.data(completed);
  }

  Future<void> syncReminderPreferences() async {
    final current = state.valueOrNull;
    if (current == null || current.isDemoMode) return;
    final reminderPrefs = await NotificationService.exportReminderPreferences();
    final updated = current.copyWith(
      notificationsEnabled: reminderPrefs['notificationsEnabled'] as bool?,
      profilePreferences: {
        ...current.profilePreferences,
        'reminders': reminderPrefs,
      },
    );
    await _repo.updateUserProfile(updated);
    if (mounted) state = AsyncValue.data(updated);
  }

  Future<void> logout() async {
    _isTransitioningAuth = true;
    try {
      try {
        await _ref.read(wearableRepositoryProvider).disconnect();
      } catch (_) {}
      await _repo.logout();
      await _demoNotifier.setDemoMode(false);
      _ref.read(cloudSyncErrorProvider.notifier).state = null;
      _ref.read(insightsReportTypeProvider.notifier).state = 'Weekly';
      if (mounted) state = const AsyncValue.data(null);
      _bumpSessionEpoch();
    } finally {
      _isTransitioningAuth = false;
    }
  }

  Future<void> updateUser(UserModel user) async {
    await _repo.updateUserProfile(user);
    final refreshed = await _repo.getCurrentUser() ?? user;
    if (mounted) state = AsyncValue.data(refreshed);
  }

  Future<void> deleteAccount() async {
    _isTransitioningAuth = true;
    try {
      try {
        await _ref.read(wearableRepositoryProvider).disconnect();
      } catch (_) {}
      await _repo.deleteAccount();
      await _demoNotifier.setDemoMode(false);
      if (mounted) state = const AsyncValue.data(null);
      _bumpSessionEpoch();
    } finally {
      _isTransitioningAuth = false;
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

// ----------------------------------------------------
// 4. WEARABLE CONTROLLER
// ----------------------------------------------------
class WearableState {
  final bool isScanning;
  final bool isConnected;
  final bool isDemoActive;
  final BleDeviceInfo? connectedDevice;
  final List<BleDeviceInfo> discoveredDevices;
  final SensorData? latestReading;
  final String? errorMessage;

  const WearableState({
    this.isScanning = false,
    this.isConnected = false,
    this.isDemoActive = false,
    this.connectedDevice,
    this.discoveredDevices = const [],
    this.latestReading,
    this.errorMessage,
  });

  WearableState copyWith({
    bool? isScanning,
    bool? isConnected,
    bool? isDemoActive,
    BleDeviceInfo? connectedDevice,
    bool clearConnectedDevice = false,
    List<BleDeviceInfo>? discoveredDevices,
    SensorData? latestReading,
    bool clearLatestReading = false,
    String? errorMessage,
  }) {
    return WearableState(
      isScanning: isScanning ?? this.isScanning,
      isConnected: isConnected ?? this.isConnected,
      isDemoActive: isDemoActive ?? this.isDemoActive,
      connectedDevice: clearConnectedDevice
          ? null
          : (connectedDevice ?? this.connectedDevice),
      discoveredDevices: discoveredDevices ?? this.discoveredDevices,
      latestReading: clearLatestReading
          ? null
          : (latestReading ?? this.latestReading),
      errorMessage: errorMessage,
    );
  }
}

final wearableProvider = StateNotifierProvider<WearableController, WearableState>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.read(wearableRepositoryProvider);
  final user = ref.watch(authStateProvider).value;
  final demoSetting = ref.watch(demoModeProvider);
  final isDemoMode = user != null && (user.isDemoMode || demoSetting);
  return WearableController(
    repo,
    user?.id ?? 'default_user',
    isDemoMode: isDemoMode,
  );
});

class WearableController extends StateNotifier<WearableState> {
  final WearableRepository _repo;
  final String _userId;
  final bool _isDemoMode;
  StreamSubscription<List<BleDeviceInfo>>? _devicesSub;
  StreamSubscription<SensorData>? _telemetrySub;
  StreamSubscription<bool>? _connSub;
  DateTime _lastPersistAt = DateTime.fromMillisecondsSinceEpoch(0);

  WearableController(
    this._repo,
    this._userId, {
    required bool isDemoMode,
  })  : _isDemoMode = isDemoMode,
        super(
          WearableState(
            isDemoActive: isDemoMode,
            latestReading:
                isDemoMode ? SensorData.simulatedDemoReading() : null,
          ),
        ) {
    if (!isDemoMode && _repo.isDemoActive) {
      _repo.disconnect();
    }

    _devicesSub = _repo.discoveredDevices.listen((devices) {
      final visibleDevices = _isDemoMode
          ? devices
          : devices.where((d) => !d.id.startsWith('DEMO:')).toList();
      if (mounted) state = state.copyWith(discoveredDevices: visibleDevices);
    });

    _telemetrySub = _repo.telemetryStream.listen((reading) {
      if (reading.isSimulated && !_isDemoMode) {
        return;
      }
      if (mounted) state = state.copyWith(latestReading: reading);
      final now = DateTime.now();
      if (!reading.isSimulated &&
          now.difference(_lastPersistAt).inSeconds >= 15 &&
          _userId != 'demo_user_001' &&
          _userId != 'default_user') {
        _lastPersistAt = now;
        _repo.saveReading(_userId, reading);
      }
    });

    _connSub = _repo.connectionStateStream.listen((connected) {
      if (mounted) {
        final demoConn = connected && _repo.isDemoActive && _isDemoMode;
        final isNowConnected =
            connected && (!_repo.isDemoActive || _isDemoMode);
        state = state.copyWith(
          isConnected: isNowConnected,
          clearConnectedDevice: !isNowConnected,
          isDemoActive: demoConn || (_isDemoMode && !connected),
          clearLatestReading: !isNowConnected && !_isDemoMode,
        );
      }
    });
  }

  Future<void> startScan() async {
    state = state.copyWith(isScanning: true, errorMessage: null);
    try {
      await _repo.startScan(includeDemoDevice: _isDemoMode);
    } catch (e) {
      if (mounted) state = state.copyWith(errorMessage: e.toString());
    } finally {
      if (mounted) state = state.copyWith(isScanning: false);
    }
  }

  Future<void> stopScan() async {
    await _repo.stopScan();
    if (mounted) state = state.copyWith(isScanning: false);
  }

  Future<void> connect(BleDeviceInfo device) async {
    if (device.id.startsWith('DEMO:') && !_isDemoMode) {
      throw Exception('Enable Demo Mode in Profile to connect the simulated band.');
    }
    try {
      await _repo.connect(device);
      state = state.copyWith(
        connectedDevice: device,
        isConnected: true,
        isDemoActive: _repo.isDemoActive,
        errorMessage: null,
      );
      await _repo.saveDeviceConnection(
        _userId,
        device: device,
        connected: true,
      );
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      rethrow;
    }
  }

  Future<void> disconnect() async {
    final prev = state.connectedDevice;
    await _repo.disconnect();
    state = state.copyWith(
      isConnected: false,
      clearConnectedDevice: true,
      isDemoActive: _isDemoMode,
      clearLatestReading: !_isDemoMode,
    );
    if (prev != null) {
      await _repo.saveDeviceConnection(
        _userId,
        device: prev,
        connected: false,
      );
    }
  }

  @override
  void dispose() {
    _devicesSub?.cancel();
    _telemetrySub?.cancel();
    _connSub?.cancel();
    super.dispose();
  }
}

// ----------------------------------------------------
// 5. MOOD TRACKING CONTROLLER
// ----------------------------------------------------
final StateNotifierProvider<MoodController, List<MoodEntry>> moodEntriesProvider =
    StateNotifierProvider<MoodController, List<MoodEntry>>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.read(moodRepositoryProvider);
  final uid = ref.watch(currentUserIdProvider);
  late final MoodController controller;
  controller = MoodController(
    repo,
    uid,
    onMoodChanged: (String? latestMood) async {
      // insightsReportProvider & moodAnalyticsProvider watch moodEntriesProvider directly.
      await ref.read(digitalTwinProvider.notifier).refresh();
      if (latestMood != null) {
        await ref.read(gardenStateProvider.notifier).recordMoodCheckIn(latestMood);
      }
      final moods = controller.currentMoods;
      final twin = ref.read(digitalTwinProvider).valueOrNull;
      final activityCount =
          ref.read(activityHistoryProvider).valueOrNull?.length ?? 0;
      await ref.read(gardenStateProvider.notifier).syncWithWellbeing(
            moods: moods,
            twin: twin,
            activityCount: activityCount,
          );
    },
  );
  return controller;
});

class MoodController extends StateNotifier<List<MoodEntry>> {
  final MoodRepository _repo;
  final String _userId;
  final Future<void> Function(String? mood)? _onMoodChanged;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  List<MoodEntry> get currentMoods => state;

  MoodController(
    this._repo,
    this._userId, {
    Future<void> Function(String? mood)? onMoodChanged,
  })  : _onMoodChanged = onMoodChanged,
        super([]) {
    loadMoods();
    _listenForReconnectSync();
  }

  void _listenForReconnectSync() {
    if (_userId == 'demo_user_001' || _userId == 'default_user') return;
    try {
      _connectivitySub = Connectivity().onConnectivityChanged.listen((results) async {
        final hasNetwork = results.any((r) => r != ConnectivityResult.none);
        if (!hasNetwork || !mounted) return;
        final pending = await FirestoreService.getPendingSyncCount(_userId);
        if (pending > 0) {
          final synced = await FirestoreService.flushPendingSync(_userId);
          if (synced > 0 && mounted) {
            await loadMoods();
          }
        }
      });
    } catch (_) {
      // Safe fallback in headless unit tests where Connectivity plugin is unavailable
    }
  }

  Future<void> loadMoods() async {
    final list = await _repo.getMoods(_userId);
    if (mounted) state = list;
  }

  Future<void> addMood({
    required String mood,
    int? intensity,
    int? stressLevel,
    String? notes,
    List<String> tags = const [],
  }) async {
    final derivedValence = intensity ?? _deriveValence(mood, stressLevel);
    final newEntry = MoodEntry(
      id: 'mood_${DateTime.now().microsecondsSinceEpoch}',
      userId: _userId,
      mood: mood,
      intensity: derivedValence,
      stressLevel: stressLevel,
      notes: notes,
      emotionTags: tags,
      timestamp: DateTime.now(),
    );
    await _repo.saveMood(_userId, newEntry);
    if (mounted) {
      state = [
        newEntry,
        ...state.where((e) => e.id != newEntry.id),
      ];
    }
    await _onMoodChanged?.call(mood);
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  int _deriveValence(String mood, int? stressLevel) {
    final s = (stressLevel ?? 4).clamp(1, 10);
    switch (mood.toLowerCase()) {
      case 'happy':
        return (9 - (s ~/ 3)).clamp(5, 10);
      case 'calm':
        return (8 - (s ~/ 4)).clamp(5, 9);
      case 'neutral':
        return (6 - (s ~/ 5)).clamp(4, 7);
      case 'stressed':
        return (8 - (s ~/ 2)).clamp(2, 6);
      case 'anxious':
        return (8 - (s ~/ 2)).clamp(2, 6);
      case 'sad':
        return (7 - (s ~/ 2)).clamp(2, 6);
      default:
        return (8 - (s ~/ 2)).clamp(3, 8);
    }
  }

  Future<void> deleteMood(String entryId) async {
    await _repo.deleteMood(_userId, entryId);
    if (mounted) state = state.where((e) => e.id != entryId).toList();
    await _onMoodChanged?.call(null);
  }
}

// ----------------------------------------------------
// 5A-2. PRIVATE VIDEO CHECK-INS CONTROLLER
// ----------------------------------------------------
final StateNotifierProvider<VideoCheckinController, List<VideoCheckinRecord>>
    videoCheckinsProvider =
    StateNotifierProvider<VideoCheckinController, List<VideoCheckinRecord>>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.read(videoCheckinRepositoryProvider);
  final uid = ref.watch(currentUserIdProvider);
  return VideoCheckinController(
    repo,
    uid,
    onChanged: () async {
      await ref.read(digitalTwinProvider.notifier).refresh();
    },
  );
});

class VideoCheckinController extends StateNotifier<List<VideoCheckinRecord>> {
  final VideoCheckinRepository _repo;
  final String _userId;
  final Future<void> Function()? _onChanged;

  VideoCheckinController(
    this._repo,
    this._userId, {
    Future<void> Function()? onChanged,
  })  : _onChanged = onChanged,
        super([]) {
    loadVideoCheckins();
  }

  Future<void> loadVideoCheckins() async {
    final list = await _repo.getVideoCheckins(_userId);
    if (mounted) state = list;
  }

  Future<VideoCheckinRecord> saveVideoCheckin({
    required String tempVideoPath,
    required int durationSeconds,
    required bool audioEnabled,
    String? writtenReflection,
    String? mood,
    int? stressLevel,
    List<String> tags = const [],
    bool transcriptionConsent = false,
    String? speechTranscription,
    bool allowInsightAndMindyUse = true,
  }) async {
    final saved = await _repo.saveVideoCheckin(
      uid: _userId,
      tempVideoPath: tempVideoPath,
      durationSeconds: durationSeconds,
      audioEnabled: audioEnabled,
      writtenReflection: writtenReflection,
      mood: mood,
      stressLevel: stressLevel,
      tags: tags,
      transcriptionConsent: transcriptionConsent,
      speechTranscription: speechTranscription,
      allowInsightAndMindyUse: allowInsightAndMindyUse,
    );
    if (mounted) {
      state = [saved, ...state.where((v) => v.id != saved.id)];
    }
    if (_onChanged != null) {
      await _onChanged!();
    }
    return saved;
  }

  Future<VideoCheckinRecord> retryUpload(VideoCheckinRecord record) async {
    final updated = await _repo.retryUpload(record);
    if (mounted) {
      state = [
        for (final item in state) item.id == updated.id ? updated : item,
      ];
    }
    return updated;
  }

  Future<void> deleteVideoCheckin(VideoCheckinRecord record) async {
    await _repo.deleteVideoCheckin(record);
    if (mounted) {
      state = state.where((v) => v.id != record.id).toList();
    }
    if (_onChanged != null) {
      await _onChanged!();
    }
  }
}

// ----------------------------------------------------
// 5B. DIGITAL GARDEN & ACTIVITIES UNIFIED CONTROLLERS
// ----------------------------------------------------
final StateNotifierProvider<GardenNotifier, AsyncValue<DigitalGardenState>>
    gardenStateProvider =
        StateNotifierProvider<GardenNotifier, AsyncValue<DigitalGardenState>>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.watch(gardenRepositoryProvider);
  final uid = ref.watch(currentUserIdProvider);
  return GardenNotifier(
    repo,
    uid,
    onProgressChanged: () {
      // insightsReportProvider watches gardenStateProvider reactively.
      ref.read(digitalTwinProvider.notifier).refresh();
    },
  );
});

class GardenNotifier extends StateNotifier<AsyncValue<DigitalGardenState>> {
  final GardenRepository _repo;
  final String _userId;
  final VoidCallback? _onProgressChanged;

  GardenNotifier(
    this._repo,
    this._userId, {
    VoidCallback? onProgressChanged,
  })  : _onProgressChanged = onProgressChanged,
        super(const AsyncValue.loading()) {
    loadGarden();
  }

  Future<void> loadGarden() async {
    try {
      var garden = await _repo.getGardenState(_userId);
      final moods = await FirestoreService.getMoodEntries(_userId);
      if (moods.isNotEmpty) {
        final snapshot = GardenWellbeingCalculator.calculate(moods: moods);
        if (snapshot.state != garden.wellbeingState ||
            (snapshot.score - garden.wellbeingScore).abs() > 0.01 ||
            (snapshot.vitality - garden.flowerVitality).abs() > 0.001) {
          garden = garden.copyWith(
            wellbeingState: snapshot.state,
            wellbeingScore: snapshot.score,
            flowerVitality: snapshot.vitality,
          );
          await _repo.saveGardenState(garden);
        }
      }
      if (mounted) state = AsyncValue.data(garden);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> waterPlant(String plantId) async {
    try {
      final updated = await _repo.waterPlant(_userId, plantId);
      if (mounted) state = AsyncValue.data(updated);
      _onProgressChanged?.call();
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> plantSeed(
    PlantType type,
    double x,
    double y, {
    String variety = '',
    double rotation = 0.0,
    double scale = 1.0,
  }) async {
    try {
      final updated = await _repo.plantSeed(
        _userId,
        type,
        x,
        y,
        variety: variety,
        rotation: rotation,
        scale: scale,
      );
      if (mounted) state = AsyncValue.data(updated);
      _onProgressChanged?.call();
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> placeDecoration(
    DecorationType type,
    double x,
    double y, {
    double rotation = 0.0,
    double scale = 1.0,
  }) async {
    try {
      final updated = await _repo.placeDecoration(
        _userId,
        type,
        x,
        y,
        rotation: rotation,
        scale: scale,
      );
      if (mounted) state = AsyncValue.data(updated);
      _onProgressChanged?.call();
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> commitEditedLayout({
    required List<GardenPlant> plants,
    required List<GardenDecoration> decorations,
  }) async {
    try {
      final updated = await _repo.commitEditedLayout(
        _userId,
        plants: plants,
        decorations: decorations,
      );
      if (mounted) state = AsyncValue.data(updated);
      _onProgressChanged?.call();
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> updatePlantTransform(
    String plantId, {
    double? x,
    double? y,
    double? rotation,
    double? scale,
  }) async {
    try {
      final updated = await _repo.updatePlantTransform(
        _userId,
        plantId,
        x: x,
        y: y,
        rotation: rotation,
        scale: scale,
      );
      if (mounted) state = AsyncValue.data(updated);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateDecorationTransform(
    String decorId, {
    double? x,
    double? y,
    double? rotation,
    double? scale,
  }) async {
    try {
      final updated = await _repo.updateDecorationTransform(
        _userId,
        decorId,
        x: x,
        y: y,
        rotation: rotation,
        scale: scale,
      );
      if (mounted) state = AsyncValue.data(updated);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> removePlant(String plantId) async {
    try {
      final updated = await _repo.removePlant(_userId, plantId);
      if (mounted) state = AsyncValue.data(updated);
      _onProgressChanged?.call();
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> removeDecoration(String decorId) async {
    try {
      final updated = await _repo.removeDecoration(_userId, decorId);
      if (mounted) state = AsyncValue.data(updated);
      _onProgressChanged?.call();
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> setWeather(GardenWeather weather) async {
    try {
      final updated = await _repo.setWeather(_userId, weather);
      if (mounted) state = AsyncValue.data(updated);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> claimChallenge(String challengeId, int rewardXP) async {
    try {
      final updated = await _repo.claimChallenge(_userId, challengeId, rewardXP);
      if (mounted) state = AsyncValue.data(updated);
      _onProgressChanged?.call();
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> recordMoodCheckIn(String mood) async {
    try {
      final updated = await _repo.recordWellnessBoost(
        _userId,
        reason: 'Logged $mood mood check-in — sanctuary nourished.',
        xp: 10,
        icon: '🪷',
        category: 'mood',
      );
      if (mounted) state = AsyncValue.data(updated);
    } catch (_) {}
  }

  Future<void> recordActivityCompletion(
    String activityTitle, {
    bool awardXp = true,
    int xpAmount = HealthyRewardPolicy.baseSessionXP,
  }) async {
    try {
      final updated = await _repo.recordWellnessBoost(
        _userId,
        reason: awardXp
            ? 'Completed $activityTitle — sanctuary plants blossomed (+$xpAmount XP).'
            : 'Enjoyed mindful free play ($activityTitle).',
        xp: awardXp ? xpAmount : 0,
        icon: '🌿',
        category: 'activity',
      );
      if (mounted) state = AsyncValue.data(updated);
      _onProgressChanged?.call();
    } catch (_) {}
  }

  /// Synchronizes the Digital Garden's adaptive flower wellbeing state with
  /// the latest mood check-in history and Digital Twin profile.
  Future<void> syncWithWellbeing({
    required List<MoodEntry> moods,
    DigitalTwinModel? twin,
    int activityCount = 0,
  }) async {
    try {
      final updated = await _repo.syncWellbeingState(
        _userId,
        moods: moods,
        twin: twin,
        activityCount: activityCount,
      );
      if (mounted) state = AsyncValue.data(updated);
    } catch (_) {}
  }
}

final activityHistoryProvider = StateNotifierProvider<ActivityHistoryNotifier,
        AsyncValue<List<ActivityCompletionRecord>>>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.watch(activityRepositoryProvider);
  final uid = ref.watch(currentUserIdProvider);
  late final ActivityHistoryNotifier notifier;
  notifier = ActivityHistoryNotifier(
    repo,
    uid,
    onCompleted: (record, xpEarned) async {
      final activity = resolveCatalogActivityById(record.activityId);
      if (record.contextSnapshot != null || record.activityId == 'calm-flow') {
        final snap = record.contextSnapshot ?? const <String, dynamic>{};
        final diffRaw = snap['difficulty']?.toString() ?? 'gentle';
        final diff = GameDifficulty.values.firstWhere(
          (d) => d.name == diffRaw,
          orElse: () => GameDifficulty.gentle,
        );
        final metrics = GameResultMetrics(
          score: (snap['score'] as num?)?.toInt() ?? 100,
          maxScore: (snap['maxScore'] as num?)?.toInt() ?? 100,
          difficulty: diff,
          levelReached: (snap['levelReached'] as num?)?.toInt() ?? 1,
          highlightLabel: snap['highlightLabel']?.toString() ?? 'Completed',
        );
        await ref.read(gameProgressProvider.notifier).recordCompletedRun(
              gameId: record.activityId,
              metrics: metrics,
              durationSeconds: record.durationSeconds,
              xpAwarded: xpEarned,
            );
      }
      await ref.read(gardenStateProvider.notifier).recordActivityCompletion(
            activity.title,
            awardXp: xpEarned > 0,
            xpAmount: xpEarned,
          );
      await ref.read(digitalTwinProvider.notifier).refresh();
    },
  );
  return notifier;
});

final gameProgressProvider = StateNotifierProvider<GameProgressNotifier,
    Map<String, GameProgressRecord>>((ref) {
  ref.watch(sessionEpochProvider);
  final uid = ref.watch(currentUserIdProvider);
  return GameProgressNotifier(uid);
});

class GameProgressNotifier
    extends StateNotifier<Map<String, GameProgressRecord>> {
  final String _userId;

  GameProgressNotifier(this._userId) : super(const {}) {
    loadAll();
  }

  Future<void> loadAll() async {
    final raw = await FirestoreService.getAllGameProgress(_userId);
    if (!mounted) return;
    final parsed = <String, GameProgressRecord>{};
    for (final entry in raw.entries) {
      parsed[entry.key] = GameProgressRecord.fromMap(entry.value);
    }
    state = parsed;
  }

  Future<GameProgressRecord> recordCompletedRun({
    required String gameId,
    required GameResultMetrics metrics,
    required int durationSeconds,
    required int xpAwarded,
  }) async {
    final existing = state[gameId] ??
        GameProgressRecord(gameId: gameId, userId: _userId);
    final updated = existing.recordRun(
      metrics: metrics,
      durationSeconds: durationSeconds,
      xpAwarded: xpAwarded,
    );
    await FirestoreService.saveGameProgress(_userId, gameId, updated.toMap());
    if (mounted) {
      state = {...state, gameId: updated};
    }
    return updated;
  }

  Future<void> unlockLevel(String gameId, int level) async {
    final existing = state[gameId] ??
        GameProgressRecord(gameId: gameId, userId: _userId);
    if (level <= existing.highestLevelUnlocked) return;
    final updated = GameProgressRecord(
      gameId: gameId,
      userId: _userId,
      personalBestScore: existing.personalBestScore,
      highestLevelUnlocked: level,
      bestTimeSeconds: existing.bestTimeSeconds,
      bestAccuracyPercent: existing.bestAccuracyPercent,
      totalSessionsCompleted: existing.totalSessionsCompleted,
      lastPlayedAt: existing.lastPlayedAt,
      recentRuns: existing.recentRuns,
    );
    await FirestoreService.saveGameProgress(_userId, gameId, updated.toMap());
    if (mounted) {
      state = {...state, gameId: updated};
    }
  }
}

class ActivityHistoryNotifier
    extends StateNotifier<AsyncValue<List<ActivityCompletionRecord>>> {
  final ActivityRepository _repo;
  final String _userId;
  final Future<void> Function(ActivityCompletionRecord, int xpEarned)?
      _onCompleted;

  ActivityHistoryNotifier(
    this._repo,
    this._userId, {
    Future<void> Function(ActivityCompletionRecord, int xpEarned)? onCompleted,
  })  : _onCompleted = onCompleted,
        super(const AsyncValue.loading()) {
    loadHistory();
  }

  List<ActivityCompletionRecord> get currentRecords => state.value ?? const [];

  Future<void> loadHistory() async {
    try {
      final records = await _repo.getRecentCompletions(_userId);
      if (mounted) state = AsyncValue.data(records);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<int> logCompletion(ActivityCompletionRecord record) async {
    // Idempotency guard: prevent duplicate XP for the same session ID.
    if (currentRecords.any((r) => r.id == record.id)) {
      return 0;
    }
    final xpEarned = HealthyRewardPolicy.xpForNewCompletion(currentRecords);
    try {
      await _repo.logActivityCompletion(_userId, record);
      await loadHistory();
      if (_onCompleted != null) {
        await _onCompleted!(record, xpEarned);
      }
      return xpEarned;
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
      return 0;
    }
  }

  Future<void> clearHistory() async {
    try {
      await _repo.clearActivityHistory(_userId);
      if (mounted) state = const AsyncValue.data([]);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }
}

// ----------------------------------------------------
// 6. DIGITAL TWIN CONTROLLER
// ----------------------------------------------------
final digitalTwinProvider = StateNotifierProvider<DigitalTwinController, AsyncValue<DigitalTwinModel>>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.read(digitalTwinRepositoryProvider);
  final uid = ref.watch(currentUserIdProvider);
  return DigitalTwinController(repo, uid);
});

class DigitalTwinController extends StateNotifier<AsyncValue<DigitalTwinModel>> {
  final DigitalTwinRepository _repo;
  final String _userId;

  DigitalTwinController(this._repo, this._userId) : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    if (!state.hasValue && mounted) {
      state = const AsyncValue.loading();
    }
    try {
      final twin = await _repo.getTwinProfile(_userId);
      if (mounted) state = AsyncValue.data(twin);
    } catch (e, st) {
      if (mounted && !state.hasValue) {
        state = AsyncValue.error(e, st);
      }
    }
  }
}

// ----------------------------------------------------
// 7. MINDY AI CHAT CONTROLLER
// ----------------------------------------------------
class MindyChatState {
  final List<ChatMessage> messages;
  final bool isTyping;
  final bool isListening;
  final String selectedLanguage;
  final String? voiceError;
  final String? lastAiProvider;
  final String? lastFailureCategory;

  const MindyChatState({
    this.messages = const [],
    this.isTyping = false,
    this.isListening = false,
    this.selectedLanguage = 'English',
    this.voiceError,
    this.lastAiProvider,
    this.lastFailureCategory,
  });

  MindyChatState copyWith({
    List<ChatMessage>? messages,
    bool? isTyping,
    bool? isListening,
    String? selectedLanguage,
    String? voiceError,
    String? lastAiProvider,
    String? lastFailureCategory,
    bool clearVoiceError = false,
    bool clearFailureCategory = false,
  }) {
    return MindyChatState(
      messages: messages ?? this.messages,
      isTyping: isTyping ?? this.isTyping,
      isListening: isListening ?? this.isListening,
      selectedLanguage: selectedLanguage ?? this.selectedLanguage,
      voiceError: clearVoiceError ? null : (voiceError ?? this.voiceError),
      lastAiProvider: lastAiProvider ?? this.lastAiProvider,
      lastFailureCategory: clearFailureCategory
          ? null
          : (lastFailureCategory ?? this.lastFailureCategory),
    );
  }
}

final mindyChatProvider = StateNotifierProvider<MindyChatController, MindyChatState>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.read(mindyChatRepositoryProvider);
  final voiceService = ref.read(voiceServiceProvider);
  final user = ref.watch(authStateProvider).value;
  return MindyChatController(
    ref,
    repo,
    voiceService,
    user?.id ?? 'default_user',
    user?.fullName ?? 'Friend',
    _normalizePreferredLanguage(user?.preferredLanguage ?? 'English'),
  );
});

String _normalizePreferredLanguage(String raw) {
  final lower = raw.toLowerCase();
  if (lower.contains('tanglish')) return 'Tanglish';
  if (lower.contains('tamil')) return 'Tamil';
  return 'English';
}

class MindyChatController extends StateNotifier<MindyChatState> {
  final Ref _ref;
  final MindyChatRepository _repo;
  final VoiceService _voice;
  final String _userId;
  final String _userName;

  MindyChatController(
    this._ref,
    this._repo,
    this._voice,
    this._userId,
    this._userName,
    String initialLang,
  ) : super(MindyChatState(selectedLanguage: initialLang)) {
    loadChat();
  }

  void setLanguage(String lang) {
    state = state.copyWith(selectedLanguage: _normalizePreferredLanguage(lang));
  }

  Future<void> loadChat() async {
    final history = await _repo.getMessages(_userId);
    if (!mounted) return;
    if (state.messages.isNotEmpty || state.isTyping) return;
    if (history.isEmpty) {
      state = state.copyWith(
        messages: ChatMessage.initialGreeting(_userName, state.selectedLanguage),
      );
    } else {
      state = state.copyWith(messages: history);
    }
  }

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty || state.isTyping) return;

    final userMsg = ChatMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      text: text.trim(),
      isUser: true,
      timestamp: DateTime.now(),
      language: state.selectedLanguage,
    );

    var vitalsContext = <String, dynamic>{};
    try {
      final moods = _ref.read(moodEntriesProvider);
      final activities =
          _ref.read(activityHistoryProvider).valueOrNull ?? const [];
      final analysis = _ref.read(advancedWellnessAnalysisProvider);
      final wearable = _ref.read(wearableProvider);
      final twin = _ref.read(digitalTwinProvider).valueOrNull;
      final garden = _ref.read(gardenStateProvider).valueOrNull;
      final latestActivity = activities.isNotEmpty ? activities.first : null;
      final latestScore = latestActivity?.contextSnapshot?['score'] as num?;

      vitalsContext = <String, dynamic>{
        ...analysis.mindyContext.toVitalsPayload(),
        if (moods.isNotEmpty) 'mood': moods.first.mood,
        if (moods.isNotEmpty && moods.first.stressLevel != null)
          'stressLevel': moods.first.stressLevel,
        'activitiesCount': activities.length,
        if (latestActivity != null)
          'recentActivity': latestActivity.activityTitle,
        if (latestScore != null) 'recentGameScore': latestScore.toInt(),
        if (twin != null) ...{
          'twinWellbeing': twin.wellbeingScore.round(),
          'emotionalTrend': twin.emotionalTrend,
        },
        if (garden != null) ...{
          'gardenXP': garden.lifetimeGardenXP,
          'gardenPlants': garden.plants.length,
        },
        if (wearable.latestReading != null &&
            wearable.latestReading!.heartRate != null)
          'heartRate': wearable.latestReading!.heartRate,
      };
    } catch (_) {}

    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isTyping: true,
      clearVoiceError: true,
    );
    try {
      await _repo.saveMessage(_userId, userMsg);
    } catch (_) {}

    try {
      final detectedLang =
          GeminiAiService.detectLanguage(text, state.selectedLanguage);
      if (mounted && detectedLang != state.selectedLanguage) {
        state = state.copyWith(selectedLanguage: detectedLang);
      }
      final aiRes = await _repo.getDetailedAiResponse(
        userMessage: text,
        language: detectedLang,
        userName: _userName,
        history: state.messages,
        vitals: vitalsContext,
      );

      final aiMsg = ChatMessage(
        id: 'msg_${DateTime.now().millisecondsSinceEpoch + 1}',
        text: aiRes.reply,
        isUser: false,
        timestamp: DateTime.now(),
        language: detectedLang,
        isCrisisAlert: aiRes.isCrisisAlert,
        suggestedActivityId: aiRes.suggestedActivityId,
        suggestedActivityTitle: aiRes.suggestedActivityTitle,
        provider: aiRes.provider,
      );

      if (mounted) {
        state = state.copyWith(
          messages: [...state.messages, aiMsg],
          isTyping: false,
          lastAiProvider: aiRes.provider,
          lastFailureCategory: aiRes.failureCategory,
          clearFailureCategory: aiRes.failureCategory == null,
        );
      }
      try {
        await _repo.saveMessage(_userId, aiMsg);
      } catch (_) {}
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
          isTyping: false,
          lastAiProvider: 'connection-error',
          lastFailureCategory: 'network',
        );
      }
    }
  }

  Future<void> retryLastFailedMessage() async {
    if (state.isTyping || state.messages.isEmpty) return;
    final lastMsg = state.messages.last;
    if (lastMsg.isUser || lastMsg.provider != 'connection-error') return;

    final withoutError = state.messages.sublist(0, state.messages.length - 1);
    ChatMessage? lastUserMsg;
    for (int i = withoutError.length - 1; i >= 0; i--) {
      if (withoutError[i].isUser) {
        lastUserMsg = withoutError[i];
        break;
      }
    }
    if (lastUserMsg == null) return;

    state = state.copyWith(
      messages: withoutError,
      isTyping: true,
      clearFailureCategory: true,
    );

    try {
      final detectedLang = GeminiAiService.detectLanguage(
        lastUserMsg.text,
        state.selectedLanguage,
      );
      final aiRes = await _repo.getDetailedAiResponse(
        userMessage: lastUserMsg.text,
        language: detectedLang,
        userName: _userName,
        history: withoutError,
      );
      if (!mounted) return;
      final aiMsg = ChatMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        text: aiRes.reply,
        isUser: false,
        timestamp: DateTime.now(),
        language: detectedLang,
        isCrisisAlert: aiRes.isCrisisAlert,
        suggestedActivityId: aiRes.suggestedActivityId,
        suggestedActivityTitle: aiRes.suggestedActivityTitle,
        provider: aiRes.provider,
      );
      state = state.copyWith(
        messages: [...withoutError, aiMsg],
        isTyping: false,
        selectedLanguage: detectedLang,
        lastAiProvider: aiRes.provider,
        lastFailureCategory: aiRes.failureCategory,
        clearFailureCategory: aiRes.failureCategory == null,
      );
      try {
        await _repo.saveMessage(_userId, aiMsg);
      } catch (_) {}
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
          isTyping: false,
          lastAiProvider: 'connection-error',
          lastFailureCategory: 'network',
        );
      }
    }
  }

  Future<bool> startVoiceInput(Function(String) onResult) async {
    state = state.copyWith(isListening: true, clearVoiceError: true);
    final ok = await _voice.initializeSpeech();
    if (!ok) {
      if (mounted) {
        state = state.copyWith(
          isListening: false,
          voiceError:
              'Microphone permission or speech recognition unavailable on this device.',
        );
      }
      return false;
    }
    await _voice.startListening(
      language: state.selectedLanguage,
      onResult: (text) {
        onResult(text);
      },
      onStopped: () {
        if (mounted) state = state.copyWith(isListening: false);
      },
    );
    return true;
  }

  void stopVoiceInput() async {
    await _voice.stopListening();
    if (mounted) state = state.copyWith(isListening: false);
  }

  void speak(String text) {
    _voice.speakText(text, state.selectedLanguage);
  }

  void stopSpeaking() {
    _voice.stopSpeaking();
  }

  Future<void> clearChat() async {
    await _repo.clearHistory(_userId);
    if (mounted) {
      state = state.copyWith(
        messages: ChatMessage.initialGreeting(_userName, state.selectedLanguage),
      );
    }
  }
}

// ----------------------------------------------------
// 8. INSIGHTS & MOOD ANALYTICS CONTROLLERS
// ----------------------------------------------------
final insightsReportTypeProvider = StateProvider<String>((ref) => 'Weekly');

final moodAnalyticsRangeProvider = StateProvider<MoodAnalyticsRange>((ref) {
  ref.watch(sessionEpochProvider);
  return MoodAnalyticsRange.last7Days;
});

final moodAnalyticsProvider = Provider<MoodAnalyticsSummary>((ref) {
  final moods = ref.watch(moodEntriesProvider);
  final videoCheckins = ref.watch(videoCheckinsProvider);
  final range = ref.watch(moodAnalyticsRangeProvider);

  final permittedVideoMoods = videoCheckins
      .where((v) =>
          v.allowInsightAndMindyUse &&
          v.mood != null &&
          v.mood!.trim().isNotEmpty)
      .map(
        (v) => MoodEntry(
          id: v.id,
          userId: v.userId,
          mood: v.mood!,
          intensity:
              v.stressLevel != null ? (11 - v.stressLevel!).clamp(1, 10) : 6,
          stressLevel: v.stressLevel,
          notes: v.writtenReflection,
          emotionTags: v.tags,
          timestamp: v.timestamp,
        ),
      )
      .toList();

  return MoodAnalyticsSummary.fromEntries(
    [...moods, ...permittedVideoMoods],
    range: range,
  );
});

final advancedWellnessAnalysisProvider =
    Provider<AdvancedWellnessAnalysis>((ref) {
  final moods = ref.watch(moodEntriesProvider);
  final videos = ref.watch(videoCheckinsProvider);
  final activities =
      ref.watch(activityHistoryProvider).valueOrNull ?? const [];
  return AdvancedWellnessAnalysis.compute(
    moodEntries: moods,
    videoCheckins: videos,
    activities: activities,
  );
});

final FutureProvider<WellnessReportModel> insightsReportProvider =
    FutureProvider<WellnessReportModel>((ref) async {
  ref.watch(sessionEpochProvider);
  final repo = ref.read(insightsRepositoryProvider);
  final type = ref.watch(insightsReportTypeProvider);
  final user = ref.watch(authStateProvider).valueOrNull;
  final moods = ref.watch(moodEntriesProvider);
  final videos = ref.watch(videoCheckinsProvider);
  final activities =
      ref.watch(activityHistoryProvider).valueOrNull ?? const [];
  final garden = ref.watch(gardenStateProvider).valueOrNull;
  final twin = ref.watch(digitalTwinProvider).valueOrNull;
  return repo.getReportForUser(
    user?.id ?? 'default_user',
    type,
    preloadedMoods: moods,
    preloadedVideos: videos,
    preloadedActivities: activities,
    preloadedGarden: garden,
    preloadedTwin: twin,
  );
});

// ----------------------------------------------------
// 9. UID-ISOLATED JOURNALS, REFRAMES & CLOUD DRAWINGS
// ----------------------------------------------------
final journalsProvider = StateNotifierProvider<JournalsNotifier,
    AsyncValue<List<JournalEntry>>>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.watch(reflectionRepositoryProvider);
  final uid = ref.watch(currentUserIdProvider);
  return JournalsNotifier(repo, uid);
});

class JournalsNotifier extends StateNotifier<AsyncValue<List<JournalEntry>>> {
  final ReflectionRepository _repo;
  final String _userId;

  JournalsNotifier(this._repo, this._userId)
      : super(const AsyncValue.loading()) {
    load();
  }

  List<JournalEntry> get currentEntries => state.valueOrNull ?? const [];

  Future<void> load() async {
    try {
      final items = await _repo.getJournals(_userId);
      if (mounted) state = AsyncValue.data(items);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<JournalEntry> saveEntry(JournalEntry entry) async {
    final saved = await _repo.saveJournal(_userId, entry);
    if (mounted) {
      final next = [
        saved,
        ...currentEntries.where((e) => e.id != saved.id),
      ];
      state = AsyncValue.data(next);
    }
    return saved;
  }

  Future<void> deleteEntry(String journalId) async {
    await _repo.deleteJournal(_userId, journalId);
    if (mounted) {
      state = AsyncValue.data(
        currentEntries.where((e) => e.id != journalId).toList(),
      );
    }
  }
}

final reframesProvider = StateNotifierProvider<ReframesNotifier,
    AsyncValue<List<ReframeEntry>>>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.watch(reflectionRepositoryProvider);
  final uid = ref.watch(currentUserIdProvider);
  return ReframesNotifier(repo, uid);
});

class ReframesNotifier extends StateNotifier<AsyncValue<List<ReframeEntry>>> {
  final ReflectionRepository _repo;
  final String _userId;

  ReframesNotifier(this._repo, this._userId)
      : super(const AsyncValue.loading()) {
    load();
  }

  List<ReframeEntry> get currentEntries => state.valueOrNull ?? const [];

  Future<void> load() async {
    try {
      final items = await _repo.getReframes(_userId);
      if (mounted) state = AsyncValue.data(items);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<ReframeEntry> saveEntry(ReframeEntry entry) async {
    final saved = await _repo.saveReframe(_userId, entry);
    if (mounted) {
      final next = [
        saved,
        ...currentEntries.where((e) => e.id != saved.id),
      ];
      state = AsyncValue.data(next);
    }
    return saved;
  }

  Future<void> deleteEntry(String reframeId) async {
    await _repo.deleteReframe(_userId, reframeId);
    if (mounted) {
      state = AsyncValue.data(
        currentEntries.where((e) => e.id != reframeId).toList(),
      );
    }
  }
}

final cloudDrawingsProvider = StateNotifierProvider<CloudDrawingsNotifier,
    AsyncValue<List<CloudDrawingEntry>>>((ref) {
  ref.watch(sessionEpochProvider);
  final repo = ref.watch(reflectionRepositoryProvider);
  final uid = ref.watch(currentUserIdProvider);
  return CloudDrawingsNotifier(repo, uid);
});

class CloudDrawingsNotifier
    extends StateNotifier<AsyncValue<List<CloudDrawingEntry>>> {
  final ReflectionRepository _repo;
  final String _userId;

  CloudDrawingsNotifier(this._repo, this._userId)
      : super(const AsyncValue.loading()) {
    load();
  }

  List<CloudDrawingEntry> get currentDrawings =>
      state.valueOrNull ?? const [];

  Future<void> load() async {
    try {
      final items = await _repo.getCloudDrawings(_userId);
      if (mounted) state = AsyncValue.data(items);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<CloudDrawingEntry> saveDrawing(CloudDrawingEntry drawing) async {
    final saved = await _repo.saveCloudDrawing(_userId, drawing);
    if (mounted) {
      final next = [
        saved,
        ...currentDrawings.where((d) => d.id != saved.id),
      ];
      state = AsyncValue.data(next);
    }
    return saved;
  }

  Future<void> deleteDrawing(String drawingId) async {
    await _repo.deleteCloudDrawing(_userId, drawingId);
    if (mounted) {
      state = AsyncValue.data(
        currentDrawings.where((d) => d.id != drawingId).toList(),
      );
    }
  }
}

