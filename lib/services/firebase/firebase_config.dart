import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../firebase_options.dart';

class FirebaseConfig {
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  static bool isFirebaseConfigured = false;
  static String? initializationError;
  static String? initializationErrorCode;
  static bool isNetworkErrorOnInit = false;
  @visibleForTesting
  static bool simulateInitFailure = false;
  @visibleForTesting
  static bool simulateNetworkInitFailure = false;
  static FirebaseAuth? _testAuthOverride;
  static FirebaseFirestore? _testFirestoreOverride;
  static Future<bool>? _inFlightInit;

  static bool _isMissingNativeConfigError(Object error) {
    final msg = error.toString().toLowerCase();
    return msg.contains('channel-error') ||
        msg.contains('unable to establish connection') ||
        msg.contains('no-app') ||
        msg.contains('failed to load firebaseoptions') ||
        msg.contains('firebaseoptions has not been configured') ||
        msg.contains('default firebaseapp is not initialized');
  }

  /// Identifies temporary connectivity/network failures so session restoration
  /// can handle transient offline states separately from configuration errors.
  static bool isTransientNetworkError(Object error) {
    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      if (code == 'network-request-failed' ||
          code == 'unavailable' ||
          code == 'deadline-exceeded' ||
          code == 'timeout') {
        return true;
      }
    }
    final msg = error.toString().toLowerCase();
    return msg.contains('network-request-failed') ||
        msg.contains('network error') ||
        msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection timed out') ||
        msg.contains('timeoutexception') ||
        msg.contains('client is offline') ||
        msg.contains('unavailable');
  }

  /// Initializes Firebase Core and enables Auth/Firestore persistence when
  /// platform Firebase configuration (`DefaultFirebaseOptions.web` on Web, or
  /// native `google-services.json` / `DefaultFirebaseOptions` on Android) is
  /// available. Guards against duplicate and concurrent initialization, and
  /// never calls `Firebase.initializeApp()` without explicit options on Web.
  static Future<bool> initialize({FirebaseOptions? options}) async {
    if (options == null &&
        !simulateInitFailure &&
        !simulateNetworkInitFailure &&
        _inFlightInit != null) {
      return await _inFlightInit!;
    }

    final future = _performInitialize(options: options);
    _inFlightInit = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightInit, future)) {
        _inFlightInit = null;
      }
    }
  }

  static Future<bool> _performInitialize({FirebaseOptions? options}) async {
    initializationError = null;
    initializationErrorCode = null;
    isNetworkErrorOnInit = false;

    if (simulateNetworkInitFailure) {
      isFirebaseConfigured = false;
      isNetworkErrorOnInit = true;
      initializationErrorCode = 'network-unavailable';
      initializationError =
          'Unable to reach Firebase right now due to a network issue. Please check your connection and tap Retry.';
      return false;
    }

    if (simulateInitFailure) {
      isFirebaseConfigured = false;
      isNetworkErrorOnInit = false;
      initializationErrorCode = 'firebase-init-failed';
      initializationError =
          'Unable to initialize Firebase authentication. Please check your configuration and try again.';
      return false;
    }

    if (_testAuthOverride != null || _testFirestoreOverride != null) {
      isFirebaseConfigured = true;
      return true;
    }

    final FirebaseOptions? effectiveOptions =
        options ?? DefaultFirebaseOptions.currentPlatformOrNull;

    try {
      final bool needsAppInit = Firebase.apps.isEmpty;
      if (needsAppInit) {
        if (kIsWeb && effectiveOptions == null) {
          throw StateError(
            'FirebaseOptions must be provided explicitly before calling Firebase.initializeApp() on Flutter Web.',
          );
        }
        if (effectiveOptions != null) {
          await Firebase.initializeApp(options: effectiveOptions);
        } else {
          await Firebase.initializeApp();
        }

        if (kIsWeb) {
          try {
            await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
          } catch (e) {
            debugPrint('[FirebaseConfig] Web auth persistence notice: $e');
          }
        }

        try {
          FirebaseFirestore.instance.settings = const Settings(
            persistenceEnabled: true,
            cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
          );
        } catch (e) {
          debugPrint('[FirebaseConfig] Firestore settings notice: $e');
        }
      }

      isFirebaseConfigured = true;
      return true;
    } catch (e) {
      isFirebaseConfigured = false;
      if (isTransientNetworkError(e)) {
        isNetworkErrorOnInit = true;
        initializationErrorCode = 'network-unavailable';
        initializationError =
            'Temporary network failure while connecting to Firebase. Please check your internet connection and tap Retry.';
      } else if (effectiveOptions != null ||
          kIsWeb ||
          !_isMissingNativeConfigError(e)) {
        isNetworkErrorOnInit = false;
        initializationErrorCode = 'firebase-init-failed';
        initializationError =
            'Authentication service initialization failed: $e';
      }
      debugPrint(
        '[FirebaseConfig] Initialization notice '
        '(kIsWeb=$kIsWeb, hasOptions=${effectiveOptions != null}): $e',
      );
      return false;
    }
  }

  /// Allows unit/widget tests to inject mock FirebaseAuth & FakeFirebaseFirestore instances.
  @visibleForTesting
  static void configureForTesting({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  }) {
    _testAuthOverride = auth;
    _testFirestoreOverride = firestore;
    isFirebaseConfigured = auth != null || firestore != null;
  }

  @visibleForTesting
  static void resetForTesting() {
    _testAuthOverride = null;
    _testFirestoreOverride = null;
    _inFlightInit = null;
    isFirebaseConfigured = false;
    initializationError = null;
    initializationErrorCode = null;
    isNetworkErrorOnInit = false;
    simulateInitFailure = false;
    simulateNetworkInitFailure = false;
  }

  static FirebaseAuth? get authInstance {
    if (_testAuthOverride != null) return _testAuthOverride;
    if (!isFirebaseConfigured) return null;
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  static FirebaseFirestore? get firestoreInstance {
    if (_testFirestoreOverride != null) return _testFirestoreOverride;
    if (!isFirebaseConfigured) return null;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> isDemoModeActive() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keyDemoModeEnabled) ?? false;
  }

  static Future<void> setDemoMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyDemoModeEnabled, enabled);
  }

  static const Duration _secureStorageTimeout = Duration(seconds: 2);

  static Future<void> saveToken(String token) async {
    try {
      await _secureStorage
          .write(key: AppConstants.keyAuthToken, value: token)
          .timeout(_secureStorageTimeout);
    } catch (e) {
      debugPrint('[FirebaseConfig] Secure storage write notice: $e');
    }
  }

  static Future<String?> getToken() async {
    try {
      return await _secureStorage
          .read(key: AppConstants.keyAuthToken)
          .timeout(_secureStorageTimeout);
    } catch (e) {
      debugPrint('[FirebaseConfig] Secure storage read notice: $e');
      return null;
    }
  }

  static Future<void> clearAuth() async {
    await _deleteSecureKey(AppConstants.keyAuthToken);
    await _deleteSecureKey(AppConstants.keyUserId);
  }

  static Future<void> _deleteSecureKey(String key) async {
    try {
      await _secureStorage.delete(key: key).timeout(_secureStorageTimeout);
    } catch (e) {
      debugPrint('[FirebaseConfig] Secure storage delete notice ($key): $e');
    }
  }
}
