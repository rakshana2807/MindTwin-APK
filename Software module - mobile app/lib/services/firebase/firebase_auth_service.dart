import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/validators.dart';
import '../../features/authentication/domain/user_model.dart';
import 'firebase_config.dart';
import 'firestore_service.dart';

abstract class AuthService {
  Stream<UserModel?> authStateChanges();

  Future<UserModel> register({
    required String fullName,
    required String email,
    required String password,
    int? age,
    DateTime? dateOfBirth,
    UserGender? gender,
    required String preferredLanguage,
  });

  Future<UserModel> completeLegacyProfile({
    required String uid,
    required DateTime dateOfBirth,
    required UserGender gender,
  });

  Future<UserModel> login({
    required String email,
    required String password,
  });

  Future<UserModel> loginDemo();

  Future<void> logout();

  Future<void> sendPasswordReset(String email);

  Future<UserModel?> getCurrentUser();

  Future<void> updateUserProfile(UserModel updatedUser);

  Future<void> deleteAccount();
}

class FirebaseAuthService implements AuthService {
  final FirebaseAuth? _injectedAuth;
  final FlutterSecureStorage _secureStorage;

  FirebaseAuthService({
    FirebaseAuth? firebaseAuth,
    FlutterSecureStorage? secureStorage,
  })  : _injectedAuth = firebaseAuth,
        _secureStorage = secureStorage ?? const FlutterSecureStorage();

  FirebaseAuth? get _auth => _injectedAuth ?? FirebaseConfig.authInstance;

  static String _localCredKey(String cleanEmail) => 'local_auth_cred_$cleanEmail';

  static String _generateSalt() {
    final rand = Random.secure();
    final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String _hashPassword(String password, String salt) {
    final digest = sha256.convert(utf8.encode('$salt:$password'));
    return digest.toString();
  }

  Future<String?> _readSecure(String key) async {
    try {
      return await _secureStorage
          .read(key: key)
          .timeout(const Duration(seconds: 2), onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeSecure(String key, String value) async {
    try {
      await _secureStorage
          .write(key: key, value: value)
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  Future<void> _deleteSecure(String key) async {
    try {
      await _secureStorage
          .delete(key: key)
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  AuthFailure _mapFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return const AuthFailure(
          message: 'An account with this email already exists. Please sign in.',
          code: 'email-already-in-use',
        );
      case 'invalid-email':
        return const AuthFailure(
          message: 'Please enter a valid email address.',
          code: 'invalid-email',
        );
      case 'weak-password':
        return const AuthFailure(
          message: 'Password is too weak. Use at least 6 characters.',
          code: 'weak-password',
        );
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return const AuthFailure(
          message: 'Invalid email or password. Please check your credentials.',
          code: 'invalid-credential',
        );
      case 'user-disabled':
        return const AuthFailure(
          message: 'This account has been disabled. Please contact support.',
          code: 'user-disabled',
        );
      case 'too-many-requests':
        return const AuthFailure(
          message: 'Too many failed attempts. Please wait a moment and try again.',
          code: 'too-many-requests',
        );
      case 'network-request-failed':
        return const AuthFailure(
          message: 'Network error. Please check your internet connection.',
          code: 'network-request-failed',
        );
      case 'requires-recent-login':
        return const AuthFailure(
          message: 'For security, please sign out and sign in again before deleting your account.',
          code: 'requires-recent-login',
        );
      default:
        return AuthFailure(
          message: e.message ?? 'Authentication failed (${e.code}).',
          code: e.code,
        );
    }
  }

  bool _isRevokedSessionCode(String code) {
    switch (code) {
      case 'user-token-expired':
      case 'user-disabled':
      case 'user-not-found':
      case 'invalid-user-token':
      case 'user-mismatch':
      case 'token-expired':
      case 'requires-recent-login':
        return true;
      default:
        return false;
    }
  }

  Future<void> _clearSessionMarkersOnly() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyUserId);
    await _deleteSecure(AppConstants.keyAuthToken);
    await FirebaseConfig.setDemoMode(false);
    await FirestoreService.clearTransientGuestCaches();
  }

  Future<UserModel> _resolveUserFromFirebase(User fbUser) async {
    final existingProfile = await FirestoreService.getUserProfile(fbUser.uid);
    if (existingProfile != null) {
      await FirestoreService.migrateLegacyDataToUid(
        email: existingProfile.email.isNotEmpty
            ? existingProfile.email
            : (fbUser.email ?? ''),
        targetUid: fbUser.uid,
      );
      return existingProfile;
    }

    final email = fbUser.email?.trim().toLowerCase() ?? '';
    final fallbackName = (fbUser.displayName != null && fbUser.displayName!.trim().isNotEmpty)
        ? fbUser.displayName!.trim()
        : (email.contains('@') ? email.split('@').first.capitalize() : 'MindTwin User');

    // Leave dateOfBirth & gender null when a Firebase Auth user has no
    // Firestore profile yet so the one-time profile completion step collects
    // genuine values without fabricating age or gender.
    final user = UserModel(
      id: fbUser.uid,
      email: email,
      fullName: fallbackName,
      dateOfBirth: null,
      gender: null,
      preferredLanguage: 'English',
      isDemoMode: false,
      notificationsEnabled: true,
      createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
    );

    // Never overwrite a potentially existing remote profile if offline/cloud read failed.
    if (FirestoreService.lastCloudError == null) {
      await FirestoreService.saveUserProfile(user);
      await FirestoreService.migrateLegacyDataToUid(
        email: email,
        targetUid: user.id,
      );
    }
    return user;
  }

  @override
  Stream<UserModel?> authStateChanges() {
    final auth = _auth;
    if (auth != null) {
      return auth.authStateChanges().asyncMap((fbUser) async {
        if (fbUser == null) return null;
        return await _resolveUserFromFirebase(fbUser);
      });
    }
    return Stream.fromFuture(getCurrentUser());
  }

  @override
  Future<UserModel> register({
    required String fullName,
    required String email,
    required String password,
    int? age,
    DateTime? dateOfBirth,
    UserGender? gender,
    required String preferredLanguage,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = fullName.trim();
    if (cleanEmail.isEmpty || password.length < 6) {
      throw const AuthFailure(message: 'Invalid email or password too short.');
    }
    if (dateOfBirth != null) {
      final dobError = Validators.validateDateOfBirth(dateOfBirth);
      if (dobError != null) {
        throw AuthFailure(message: dobError);
      }
    }

    final computedAge = dateOfBirth != null
        ? UserModel.calculateAge(dateOfBirth)
        : (age ?? 21);

    final auth = _auth;
    if (auth != null) {
      try {
        final cred = await auth.createUserWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        final fbUser = cred.user;
        if (fbUser == null) {
          throw const AuthFailure(message: 'Registration did not return a user.');
        }

        try {
          await fbUser.updateDisplayName(cleanName);
        } catch (_) {}

        final user = UserModel(
          id: fbUser.uid,
          email: cleanEmail,
          fullName: cleanName,
          age: computedAge,
          dateOfBirth: dateOfBirth,
          gender: gender,
          digitalTwinType: gender?.name,
          preferredLanguage: preferredLanguage,
          isDemoMode: false,
          notificationsEnabled: true,
          createdAt: DateTime.now(),
        );

        await FirestoreService.clearTransientGuestCaches();
        await FirestoreService.saveUserProfile(user, allowInitialCompletion: true);
        await FirestoreService.migrateLegacyDataToUid(
          email: cleanEmail,
          targetUid: user.id,
        );

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AppConstants.keyUserId, user.id);
        await _writeSecure(AppConstants.keyAuthToken, 'fb_uid_${user.id}');
        await FirebaseConfig.setDemoMode(false);
        return user;
      } on FirebaseAuthException catch (e) {
        throw _mapFirebaseAuthError(e);
      }
    }

    // Local secure fallback (when google-services.json / FirebaseOptions is not configured yet)
    final prefs = await SharedPreferences.getInstance();
    final existingCred = await _readSecure(_localCredKey(cleanEmail));
    if (existingCred != null) {
      throw const AuthFailure(
        message: 'An account with this email already exists on this device. Please sign in.',
        code: 'email-already-in-use',
      );
    }

    final salt = _generateSalt();
    final hash = _hashPassword(password, salt);
    await _writeSecure(_localCredKey(cleanEmail), '$salt:$hash');

    final user = UserModel(
      id: 'usr_${cleanEmail.hashCode.abs()}',
      email: cleanEmail,
      fullName: cleanName,
      age: computedAge,
      dateOfBirth: dateOfBirth,
      gender: gender,
      digitalTwinType: gender?.name,
      preferredLanguage: preferredLanguage,
      isDemoMode: false,
      notificationsEnabled: true,
      createdAt: DateTime.now(),
    );

    await FirestoreService.clearTransientGuestCaches();
    await prefs.setString(AppConstants.keyUserId, user.id);
    await FirestoreService.saveUserProfile(user, allowInitialCompletion: true);
    await _writeSecure(AppConstants.keyAuthToken, 'local_session_${user.id}');
    await FirebaseConfig.setDemoMode(false);
    return user;
  }

  @override
  Future<UserModel> completeLegacyProfile({
    required String uid,
    required DateTime dateOfBirth,
    required UserGender gender,
  }) async {
    final dobError = Validators.validateDateOfBirth(dateOfBirth);
    if (dobError != null) {
      throw AuthFailure(message: dobError);
    }

    final existing = await FirestoreService.getUserProfile(uid);
    if (existing == null) {
      throw const AuthFailure(message: 'Unable to locate user profile for completion.');
    }

    final updated = existing.withCompletedProfile(
      dateOfBirth: dateOfBirth,
      gender: existing.gender ?? gender,
    );
    await FirestoreService.saveUserProfile(updated, allowInitialCompletion: true);
    return updated;
  }

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || password.isEmpty) {
      throw const AuthFailure(message: 'Please enter both email and password.');
    }

    final auth = _auth;
    if (auth != null) {
      try {
        final cred = await auth.signInWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        final fbUser = cred.user;
        if (fbUser == null) {
          throw const AuthFailure(message: 'Login failed: no user session returned.');
        }

        final user = await _resolveUserFromFirebase(fbUser);
        await FirestoreService.clearTransientGuestCaches();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AppConstants.keyUserId, user.id);
        await _writeSecure(AppConstants.keyAuthToken, 'fb_uid_${user.id}');
        await FirebaseConfig.setDemoMode(false);
        await FirestoreService.restoreUserWorkspace(user.id);
        return user;
      } on FirebaseAuthException catch (e) {
        throw _mapFirebaseAuthError(e);
      }
    }

    // Local salted-hash password verification when Firebase project config isn't loaded yet
    final prefs = await SharedPreferences.getInstance();
    final storedCred = await _readSecure(_localCredKey(cleanEmail));
    if (storedCred == null || !storedCred.contains(':')) {
      throw const AuthFailure(
        message: 'No account found for this email. Please register first or use Instant Demo Access.',
        code: 'user-not-found',
      );
    }

    final parts = storedCred.split(':');
    final salt = parts[0];
    final expectedHash = parts[1];
    final actualHash = _hashPassword(password, salt);
    if (actualHash != expectedHash) {
      throw const AuthFailure(
        message: 'Incorrect password. Please try again.',
        code: 'wrong-password',
      );
    }

    // Find matching local profile
    final keys = prefs.getKeys().where((k) => k.startsWith('user_profile_'));
    for (final k in keys) {
      final jsonStr = prefs.getString(k);
      if (jsonStr != null) {
        try {
          final map = Map<String, dynamic>.from(jsonDecode(jsonStr) as Map);
          if ((map['email']?.toString().toLowerCase() ?? '') == cleanEmail) {
            await FirestoreService.clearTransientGuestCaches();
            final user = UserModel.fromMap(map);
            await prefs.setString(AppConstants.keyUserId, user.id);
            await _writeSecure(AppConstants.keyAuthToken, 'local_session_${user.id}');
            await FirebaseConfig.setDemoMode(false);
            await FirestoreService.restoreUserWorkspace(user.id);
            return user;
          }
        } catch (_) {}
      }
    }

    throw const AuthFailure(
      message: 'Account profile could not be loaded. Please register again.',
    );
  }

  @override
  Future<UserModel> loginDemo() async {
    final demoUser = UserModel.demoUser();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyUserId, demoUser.id);
    await prefs.setString(FirestoreService.userProfileCacheKey(demoUser.id), jsonEncode(demoUser.toMap()));
    await _writeSecure(AppConstants.keyAuthToken, 'demo_token');
    await FirebaseConfig.setDemoMode(true);
    return demoUser;
  }

  @override
  Future<void> logout() async {
    final auth = _auth;
    if (auth != null) {
      try {
        await auth.signOut();
      } catch (e) {
        debugPrint('[FirebaseAuthService] signOut notice: $e');
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyUserId);
    await _deleteSecure(AppConstants.keyAuthToken);
    await FirebaseConfig.setDemoMode(false);
    await FirestoreService.clearTransientGuestCaches();
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty) {
      throw const AuthFailure(message: 'Please provide a valid email address.');
    }

    final auth = _auth;
    if (auth == null) {
      throw const AuthFailure(
        message: 'Firebase Authentication is not currently configured on this platform.',
      );
    }

    try {
      await auth.sendPasswordResetEmail(email: cleanEmail);
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthError(e);
    }
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    final auth = _auth;
    final prefs = await SharedPreferences.getInstance();

    if (auth != null) {
      User? fbUser = auth.currentUser;
      if (fbUser == null) {
        try {
          fbUser = await auth
              .authStateChanges()
              .first
              .timeout(
                kIsWeb
                    ? const Duration(milliseconds: 2500)
                    : const Duration(milliseconds: 1200),
                onTimeout: () => auth.currentUser,
              );
        } catch (_) {
          fbUser = auth.currentUser;
        }
      }

      if (fbUser != null) {
        // Validate token health when reachable; preserve offline sessions on network errors,
        // and force re-authentication only on explicit revoked/expired/disabled auth codes.
        try {
          await fbUser.getIdToken(false).timeout(const Duration(seconds: 3));
        } on FirebaseAuthException catch (e) {
          if (_isRevokedSessionCode(e.code)) {
            await _clearSessionMarkersOnly();
            try {
              await auth.signOut();
            } catch (_) {}
            throw AuthFailure(
              message: 'Your session expired or was revoked. Please sign in again.',
              code: e.code,
            );
          }
        } catch (_) {
          // Offline / timeout: keep the persisted authenticated Firebase user
        }

        final user = await _resolveUserFromFirebase(fbUser);
        await prefs.setString(AppConstants.keyUserId, user.id);
        await _writeSecure(AppConstants.keyAuthToken, 'fb_uid_${user.id}');
        return user;
      }

      // Allow explicit persisted Demo Mode session even when Firebase is initialized
      final cachedUid = prefs.getString(AppConstants.keyUserId);
      if (cachedUid == 'demo_user_001') {
        final secureToken = await _readSecure(AppConstants.keyAuthToken);
        if (secureToken == 'demo_token' || cachedUid == 'demo_user_001') {
          return await FirestoreService.getUserProfile('demo_user_001');
        }
      }
      return null;
    }

    // Local salted-auth / Demo fallback when Firebase native config is unavailable
    final cachedUid = prefs.getString(AppConstants.keyUserId);
    if (cachedUid == null || cachedUid.isEmpty) {
      return null;
    }
    final secureToken = await _readSecure(AppConstants.keyAuthToken);
    String? activeUid;
    if (secureToken != null && secureToken.startsWith('local_session_')) {
      activeUid = secureToken.substring('local_session_'.length);
    } else if (secureToken == 'demo_token') {
      activeUid = 'demo_user_001';
    }
    activeUid ??= cachedUid;
    return await FirestoreService.getUserProfile(activeUid);
  }

  @override
  Future<void> updateUserProfile(UserModel updatedUser) async {
    // Enforce immutability of already-selected gender / twin type across edits
    final existing = await FirestoreService.getUserProfile(updatedUser.id);
    final lockedUser = existing != null && existing.gender != null
        ? UserModel(
            id: updatedUser.id,
            email: updatedUser.email,
            fullName: updatedUser.fullName,
            age: updatedUser.age,
            dateOfBirth: updatedUser.dateOfBirth ?? existing.dateOfBirth,
            gender: existing.gender,
            digitalTwinType: existing.digitalTwinType ?? existing.gender!.name,
            profilePreferences: updatedUser.profilePreferences.isNotEmpty
                ? updatedUser.profilePreferences
                : existing.profilePreferences,
            preferredLanguage: updatedUser.preferredLanguage,
            isDemoMode: updatedUser.isDemoMode,
            notificationsEnabled: updatedUser.notificationsEnabled,
            createdAt: updatedUser.createdAt,
          )
        : updatedUser;

    final auth = _auth;
    if (auth?.currentUser != null && auth!.currentUser!.uid == lockedUser.id) {
      try {
        await auth.currentUser!.updateDisplayName(lockedUser.fullName);
      } catch (_) {}
    }
    await FirestoreService.saveUserProfile(lockedUser);
  }

  @override
  Future<void> deleteAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final currentUserId = prefs.getString(AppConstants.keyUserId);
    String? emailToClean;

    final auth = _auth;
    final fbUser = auth?.currentUser;
    if (fbUser != null) {
      emailToClean = fbUser.email?.toLowerCase();
      try {
        await fbUser.delete();
      } on FirebaseAuthException catch (e) {
        throw _mapFirebaseAuthError(e);
      }
    }

    if (currentUserId != null) {
      final cached = await FirestoreService.getUserProfile(currentUserId);
      emailToClean ??= cached?.email.toLowerCase();
      await prefs.remove(FirestoreService.userProfileCacheKey(currentUserId));
      await prefs.remove(FirestoreService.moodCollectionKey(currentUserId));
      await prefs.remove(FirestoreService.gardenStateKey(currentUserId));
      await prefs.remove(FirestoreService.activityCompletionsKey(currentUserId));
      await prefs.remove(FirestoreService.activityPreferencesKey(currentUserId));
      await prefs.remove(FirestoreService.digitalTwinKey(currentUserId));
      await prefs.remove(FirestoreService.chatCollectionKey(currentUserId));
      await prefs.remove(FirestoreService.sensorCollectionKey(currentUserId));
      await prefs.remove(FirestoreService.deviceCollectionKey(currentUserId));
      await prefs.remove(FirestoreService.videoCheckinsKey(currentUserId));
      await prefs.remove(FirestoreService.gameProgressKey(currentUserId));
      await prefs.remove(FirestoreService.pendingQueueKey(currentUserId));
      await prefs.remove(AppConstants.keyUserId);
    }
    if (emailToClean != null && emailToClean.isNotEmpty) {
      await _deleteSecure(_localCredKey(emailToClean));
    }
    await _deleteSecure(AppConstants.keyAuthToken);
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return this;
    return split(' ')
        .map((str) => str.isNotEmpty
            ? '${str[0].toUpperCase()}${str.substring(1)}'
            : '')
        .join(' ');
  }
}
