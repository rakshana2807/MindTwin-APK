import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/authentication/domain/user_model.dart';
import '../../features/mindy_chat/domain/chat_message_model.dart';
import '../../features/mood_tracking/domain/mood_entry_model.dart';
import '../../features/wearable/domain/sensor_data_model.dart';
import 'firebase_config.dart';

class FirestoreService {
  /// Optional override allowing tests to simulate network outages cleanly.
  @visibleForTesting
  static bool simulateCloudOffline = false;

  static bool get isCloudOfflineSimulated => simulateCloudOffline;

  /// Records the most recent cloud read/sync failure when online restoration fails.
  static String? lastCloudError;

  static FirebaseFirestore? get _db => FirebaseConfig.firestoreInstance;

  // Collection / Local Cache Key Helpers
  static String userProfileCacheKey(String uid) => 'user_profile_$uid';
  static String gardenStateKey(String uid) => 'firestore_users_${uid}_digitalGarden_state';
  static String activityCompletionsKey(String uid) => 'firestore_users_${uid}_activityCompletions';
  static String activityPreferencesKey(String uid) => 'firestore_users_${uid}_activityPreferences';
  static String digitalTwinKey(String uid) => 'firestore_users_${uid}_digitalTwin_state';
  static String moodCollectionKey(String uid) => 'firestore_users_${uid}_mood_entries';
  static String sensorCollectionKey(String uid) => 'firestore_users_${uid}_sensor_readings';
  static String deviceCollectionKey(String uid) => 'firestore_users_${uid}_device_connections';
  static String chatCollectionKey(String uid, [String sessionId = 'default']) =>
      'firestore_users_${uid}_chat_${sessionId}_messages';
  static String reportCollectionKey(String uid, String reportType) =>
      'firestore_users_${uid}_wellness_report_${reportType.toLowerCase()}';
  static String videoCheckinsKey(String uid) =>
      'firestore_users_${uid}_video_checkins';
  static String gameProgressKey(String uid) =>
      'firestore_users_${uid}_game_progress';
  static String journalsCollectionKey(String uid) =>
      'firestore_users_${uid}_journals';
  static String reframesCollectionKey(String uid) =>
      'firestore_users_${uid}_reframes';
  static String cloudDrawingsKey(String uid) =>
      'firestore_users_${uid}_cloud_drawings';
  static String pendingQueueKey(String uid) => 'firestore_pending_ops_$uid';
  static String migratedFlagKey(String uid) => 'firebase_migrated_$uid';

  static bool _isLocalOnlyUser(String uid) =>
      uid.trim().isEmpty || uid == 'demo_user_001' || uid == 'default_user';

  static bool _canSyncCloud(String uid) {
    if (simulateCloudOffline || _isLocalOnlyUser(uid)) return false;
    final db = _db;
    if (db == null) return false;

    final auth = FirebaseConfig.authInstance;
    if (auth != null) {
      // Security rule alignment: only issue Firestore requests when authenticated as uid
      return auth.currentUser?.uid == uid;
    }
    return true;
  }

  // Recursively converts Firestore Timestamps into ISO strings for local JSON cache.
  static dynamic _toJsonSafe(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    }
    if (value is DateTime) {
      return value.toIso8601String();
    }
    if (value is Map) {
      return value.map(
        (k, v) => MapEntry(k.toString(), _toJsonSafe(v)),
      );
    }
    if (value is List) {
      return value.map(_toJsonSafe).toList();
    }
    return value;
  }

  static DateTime _parseDateTime(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    if (raw is Map && raw['_seconds'] is num) {
      return DateTime.fromMillisecondsSinceEpoch(
        ((raw['_seconds'] as num).toInt()) * 1000,
      );
    }
    return DateTime.now();
  }

  // ---------------------------------------------------------------------------
  // OFFLINE-FIRST PENDING SYNC QUEUE
  // ---------------------------------------------------------------------------

  static Future<void> _enqueuePendingOp(
    String uid, {
    required String subPath,
    required String docId,
    required Map<String, dynamic> data,
  }) async {
    if (_isLocalOnlyUser(uid)) return;
    final prefs = await SharedPreferences.getInstance();
    final key = pendingQueueKey(uid);
    Map<String, dynamic> queue = {};
    final raw = prefs.getString(key);
    if (raw != null && raw.isNotEmpty) {
      try {
        queue = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {}
    }

    final opKey = '$subPath|$docId';
    queue[opKey] = {
      'subPath': subPath,
      'docId': docId,
      'data': _toJsonSafe(data),
    };
    await prefs.setString(key, jsonEncode(queue));
  }

  static Future<void> _removePendingOp(
    String uid, {
    required String subPath,
    required String docId,
  }) async {
    if (_isLocalOnlyUser(uid)) return;
    final prefs = await SharedPreferences.getInstance();
    final key = pendingQueueKey(uid);
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return;
    try {
      final queue = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final opKey = '$subPath|$docId';
      if (queue.remove(opKey) != null) {
        if (queue.isEmpty) {
          await prefs.remove(key);
        } else {
          await prefs.setString(key, jsonEncode(queue));
        }
      }
    } catch (_) {}
  }

  static Future<int> getPendingSyncCount(String uid) async {
    if (_isLocalOnlyUser(uid)) return 0;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(pendingQueueKey(uid));
    if (raw == null || raw.isEmpty) return 0;
    try {
      final queue = jsonDecode(raw) as Map;
      return queue.length;
    } catch (_) {
      return 0;
    }
  }

  static DocumentReference<Map<String, dynamic>> _resolveDocRef(
    FirebaseFirestore db,
    String uid,
    String subPath,
    String docId,
  ) {
    if (subPath.isEmpty) {
      return db.collection('users').doc(uid);
    }
    return db.doc('users/$uid/$subPath/$docId');
  }

  static Future<void> _enqueuePendingDeleteOp(
    String uid, {
    required String subPath,
    required String docId,
  }) async {
    if (_isLocalOnlyUser(uid)) return;
    final prefs = await SharedPreferences.getInstance();
    final key = pendingQueueKey(uid);
    Map<String, dynamic> queue = {};
    final raw = prefs.getString(key);
    if (raw != null && raw.isNotEmpty) {
      try {
        queue = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {}
    }
    final opKey = '$subPath|$docId';
    queue[opKey] = {
      'subPath': subPath,
      'docId': docId,
      'delete': true,
    };
    await prefs.setString(key, jsonEncode(queue));
  }

  static Future<Set<String>> _getPendingDeletedIds(
    String uid,
    String subPath,
  ) async {
    if (_isLocalOnlyUser(uid)) return const {};
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(pendingQueueKey(uid));
    if (raw == null || raw.isEmpty) return const {};
    try {
      final queue = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final deleted = <String>{};
      for (final val in queue.values) {
        if (val is Map &&
            val['subPath']?.toString() == subPath &&
            val['delete'] == true) {
          final id = val['docId']?.toString() ?? '';
          if (id.isNotEmpty) deleted.add(id);
        }
      }
      return deleted;
    } catch (_) {
      return const {};
    }
  }

  /// Writes to Cloud Firestore when reachable; queues idempotently for later sync when offline.
  static Future<bool> _syncDocToCloud(
    String uid, {
    required String subPath,
    required String docId,
    required Map<String, dynamic> data,
  }) async {
    if (_isLocalOnlyUser(uid)) return false;

    if (!_canSyncCloud(uid)) {
      await _enqueuePendingOp(uid, subPath: subPath, docId: docId, data: data);
      return false;
    }

    try {
      final db = _db!;
      final payload = Map<String, dynamic>.from(_toJsonSafe(data) as Map);
      await _resolveDocRef(db, uid, subPath, docId)
          .set(payload, SetOptions(merge: true))
          .timeout(const Duration(seconds: 5));
      await _removePendingOp(uid, subPath: subPath, docId: docId);
      return true;
    } catch (_) {
      await _enqueuePendingOp(uid, subPath: subPath, docId: docId, data: data);
      return false;
    }
  }

  /// Flushes queued offline writes to Cloud Firestore idempotently.
  static Future<int> flushPendingSync(String uid) async {
    if (!_canSyncCloud(uid)) return 0;
    final prefs = await SharedPreferences.getInstance();
    final key = pendingQueueKey(uid);
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return 0;

    Map<String, dynamic> queue;
    try {
      queue = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return 0;
    }
    if (queue.isEmpty) return 0;

    final db = _db!;
    int syncedCount = 0;
    final remaining = Map<String, dynamic>.from(queue);

    for (final entry in queue.entries) {
      try {
        final op = Map<String, dynamic>.from(entry.value as Map);
        final subPath = op['subPath']?.toString() ?? '';
        final docId = op['docId']?.toString() ?? '';
        if (docId.isEmpty && subPath.isNotEmpty) {
          remaining.remove(entry.key);
          continue;
        }
        if (op['delete'] == true) {
          await _resolveDocRef(db, uid, subPath, docId).delete();
          remaining.remove(entry.key);
          syncedCount++;
          continue;
        }
        final data = Map<String, dynamic>.from(op['data'] as Map);
        await _resolveDocRef(db, uid, subPath, docId)
            .set(data, SetOptions(merge: true));
        remaining.remove(entry.key);
        syncedCount++;
      } catch (_) {
        // Keep failed item in queue for next retry
      }
    }

    if (remaining.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, jsonEncode(remaining));
    }
    return syncedCount;
  }

  // ---------------------------------------------------------------------------
  // 1. USER PROFILES (users/{uid})
  // ---------------------------------------------------------------------------

  static Future<void> saveUserProfile(
    UserModel user, {
    bool allowInitialCompletion = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    var resolvedUser = user;

    // Enforce client-side immutability: once gender / twin type is locked on an
    // existing profile, prevent accidental or silent mutation.
    final existingRaw = prefs.getString(userProfileCacheKey(user.id));
    if (existingRaw != null && existingRaw.isNotEmpty) {
      try {
        final existing = UserModel.fromMap(
          Map<String, dynamic>.from(jsonDecode(existingRaw) as Map),
        );
        if (existing.gender != null) {
          resolvedUser = user.gender == existing.gender
              ? user
              : UserModel(
                  id: user.id,
                  email: user.email,
                  fullName: user.fullName,
                  age: user.age,
                  dateOfBirth: user.dateOfBirth ?? existing.dateOfBirth,
                  gender: existing.gender,
                  digitalTwinType: existing.digitalTwinType ?? existing.gender!.name,
                  profilePreferences: user.profilePreferences,
                  preferredLanguage: user.preferredLanguage,
                  isDemoMode: user.isDemoMode,
                  notificationsEnabled: user.notificationsEnabled,
                  createdAt: user.createdAt,
                );
        } else if (!allowInitialCompletion && user.gender != null) {
          // Completion helper explicitly sets gender when previously null.
          resolvedUser = user;
        }
      } catch (_) {}
    }

    final map = resolvedUser.toMap();
    await prefs.setString(userProfileCacheKey(resolvedUser.id), jsonEncode(map));

    final cloudPayload = {
      ...map,
      'uid': resolvedUser.id,
      'displayName': resolvedUser.fullName,
      'languagePreference': _mapLangShort(resolvedUser.preferredLanguage),
      'updatedAt': DateTime.now().toIso8601String(),
    };
    await _syncDocToCloud(
      resolvedUser.id,
      subPath: '',
      docId: resolvedUser.id,
      data: cloudPayload,
    );
  }

  static Future<UserModel?> getUserProfile(String uid) async {
    lastCloudError = null;
    final prefs = await SharedPreferences.getInstance();
    final localRaw = prefs.getString(userProfileCacheKey(uid));
    UserModel? localUser;
    if (localRaw != null && localRaw.isNotEmpty) {
      try {
        localUser = UserModel.fromMap(
          Map<String, dynamic>.from(jsonDecode(localRaw) as Map),
        );
      } catch (_) {}
    }

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!
            .collection('users')
            .doc(uid)
            .get()
            .timeout(const Duration(seconds: 4));
        if (snap.exists && snap.data() != null) {
          final data = Map<String, dynamic>.from(_toJsonSafe(snap.data()!) as Map);
          final cloudDobRaw = data['dateOfBirth'];
          final cloudDob = cloudDobRaw != null ? _parseDateTime(cloudDobRaw) : null;
          final normalizedCloudDob = cloudDob != null
              ? DateTime(cloudDob.year, cloudDob.month, cloudDob.day)
              : localUser?.dateOfBirth;

          // Keep original fixed gender; preserve local if cloud lacks it yet.
          final cloudGender = UserGender.tryParse(data['gender']) ??
              UserGender.tryParse(data['digitalTwinType']);
          final resolvedGender = cloudGender ?? localUser?.gender;
          final resolvedTwinType = resolvedGender?.name ??
              data['digitalTwinType']?.toString() ??
              localUser?.digitalTwinType;

          final rawAge = (data['age'] as num?)?.toInt() ?? localUser?.age ?? 22;
          final computedAge = normalizedCloudDob != null
              ? UserModel.calculateAge(normalizedCloudDob)
              : rawAge;

          final rawPrefs = data['profilePreferences'];
          final resolvedPrefs = rawPrefs is Map
              ? Map<String, dynamic>.from(rawPrefs)
              : (localUser?.profilePreferences ?? const <String, dynamic>{});

          final cloudUser = UserModel(
            id: data['id']?.toString() ?? data['uid']?.toString() ?? uid,
            email: data['email']?.toString() ?? localUser?.email ?? '',
            fullName: data['fullName']?.toString() ??
                data['displayName']?.toString() ??
                localUser?.fullName ??
                'MindTwin User',
            age: computedAge,
            dateOfBirth: normalizedCloudDob,
            gender: resolvedGender,
            digitalTwinType: resolvedTwinType,
            profilePreferences: resolvedPrefs,
            preferredLanguage: data['preferredLanguage']?.toString() ??
                _mapLangDisplay(data['languagePreference']?.toString()) ??
                localUser?.preferredLanguage ??
                'English',
            isDemoMode: data['isDemoMode'] == true,
            notificationsEnabled: data['notificationsEnabled'] ?? true,
            createdAt: _parseDateTime(data['createdAt']),
          );
          await prefs.setString(
            userProfileCacheKey(uid),
            jsonEncode(cloudUser.toMap()),
          );
          if ((cloudGender == null && localUser?.gender != null) ||
              (cloudDobRaw == null && localUser?.dateOfBirth != null)) {
            await saveUserProfile(cloudUser, allowInitialCompletion: true);
          }
          return cloudUser;
        } else if (localUser != null) {
          await saveUserProfile(localUser, allowInitialCompletion: true);
        }
      } catch (e) {
        lastCloudError = 'Could not restore cloud profile: $e';
      }
    }

    return localUser;
  }

  /// Flushes pending offline writes and warms/restores all user-owned collections
  /// from Cloud Firestore after login/session restoration.
  static Future<void> restoreUserWorkspace(String uid) async {
    lastCloudError = null;
    if (_isLocalOnlyUser(uid)) return;
    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
    }
    try {
      await Future.wait([
        getUserProfile(uid),
        getGardenState(uid),
        getMoodEntries(uid),
        getActivityCompletions(uid),
        getDigitalTwinState(uid),
        getChatMessages(uid),
        getRecentSensorReadings(uid),
        getDeviceConnections(uid),
        getVideoCheckins(uid),
        getAllGameProgress(uid),
        getJournalEntries(uid),
        getReframeEntries(uid),
        getCloudDrawings(uid),
      ]).timeout(const Duration(seconds: 5));
    } catch (e) {
      lastCloudError = 'Cloud workspace sync encountered an error: $e';
    }
  }

  /// Clears transient unauthenticated `default_user` cache buckets so stale
  /// pre-login state cannot leak onto any signed-in user.
  static Future<void> clearTransientGuestCaches() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(userProfileCacheKey('default_user'));
    await prefs.remove(gardenStateKey('default_user'));
    await prefs.remove(activityCompletionsKey('default_user'));
    await prefs.remove(activityPreferencesKey('default_user'));
    await prefs.remove(digitalTwinKey('default_user'));
    await prefs.remove(moodCollectionKey('default_user'));
    await prefs.remove(sensorCollectionKey('default_user'));
    await prefs.remove(deviceCollectionKey('default_user'));
    await prefs.remove(chatCollectionKey('default_user'));
    await prefs.remove(videoCheckinsKey('default_user'));
    await prefs.remove(gameProgressKey('default_user'));
    await prefs.remove(journalsCollectionKey('default_user'));
    await prefs.remove(reframesCollectionKey('default_user'));
    await prefs.remove(cloudDrawingsKey('default_user'));
    await prefs.remove('character_pref_default_user');
  }

  static String _mapLangShort(String lang) {
    final lower = lang.toLowerCase();
    if (lower.contains('tanglish')) return 'tanglish';
    if (lower.contains('tamil')) return 'ta';
    return 'en';
  }

  static String? _mapLangDisplay(String? shortCode) {
    switch (shortCode) {
      case 'ta':
        return 'Tamil';
      case 'tanglish':
        return 'Tanglish';
      case 'en':
        return 'English';
      default:
        return null;
    }
  }

  // ---------------------------------------------------------------------------
  // 2. DIGITAL GARDEN STATE (users/{uid}/digitalGarden/state)
  // ---------------------------------------------------------------------------

  static Future<void> saveGardenState(String uid, Map<String, dynamic> stateMap) async {
    final prefs = await SharedPreferences.getInstance();
    final key = gardenStateKey(uid);
    final sanitized = Map<String, dynamic>.from(_toJsonSafe(stateMap) as Map);
    sanitized['ownerUid'] = uid;
    sanitized['updatedAt'] = DateTime.now().toIso8601String();

    await prefs.setString(key, jsonEncode(sanitized));
    await _syncDocToCloud(uid, subPath: 'digitalGarden', docId: 'state', data: sanitized);
  }

  static Future<Map<String, dynamic>?> getGardenState(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final key = gardenStateKey(uid);
    Map<String, dynamic>? localMap;
    final raw = prefs.getString(key);
    if (raw != null && raw.isNotEmpty) {
      try {
        localMap = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {}
    }

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!.doc('users/$uid/digitalGarden/state').get();
        if (snap.exists && snap.data() != null) {
          final cloudMap = Map<String, dynamic>.from(_toJsonSafe(snap.data()!) as Map);
          cloudMap['ownerUid'] = uid;
          await prefs.setString(key, jsonEncode(cloudMap));
          return cloudMap;
        } else if (localMap != null) {
          await _syncDocToCloud(uid, subPath: 'digitalGarden', docId: 'state', data: localMap);
        }
      } catch (_) {}
    }

    return localMap;
  }

  // ---------------------------------------------------------------------------
  // 3. ACTIVITY COMPLETIONS & XP (users/{uid}/activityCompletions/{id})
  // ---------------------------------------------------------------------------

  static Future<void> saveActivityCompletion(String uid, Map<String, dynamic> record) async {
    final prefs = await SharedPreferences.getInstance();
    final key = activityCompletionsKey(uid);
    final safeRecord = Map<String, dynamic>.from(_toJsonSafe(record) as Map);
    final recId = safeRecord['id']?.toString().isNotEmpty == true
        ? safeRecord['id'].toString()
        : 'act-${DateTime.now().millisecondsSinceEpoch}';
    safeRecord['id'] = recId;

    final list = prefs.getStringList(key) ?? [];
    final existingMaps = _decodeList(list);
    existingMaps.removeWhere((m) => m['id'] == recId);
    existingMaps.insert(0, safeRecord);
    if (existingMaps.length > 200) {
      existingMaps.removeRange(200, existingMaps.length);
    }
    await prefs.setStringList(key, existingMaps.map((m) => jsonEncode(m)).toList());

    await _syncDocToCloud(
      uid,
      subPath: 'activityCompletions',
      docId: recId,
      data: safeRecord,
    );

    final summary = {
      'completionsTotal': existingMaps.length,
      'totalActivityXP': existingMaps.length * 50,
      'lastCompletedAt': safeRecord['completedAt'] ?? DateTime.now().toIso8601String(),
    };
    await prefs.setString(activityPreferencesKey(uid), jsonEncode(summary));
    await _syncDocToCloud(
      uid,
      subPath: 'activityPreferences',
      docId: 'summary',
      data: summary,
    );
  }

  static Future<List<Map<String, dynamic>>> getActivityCompletions(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final key = activityCompletionsKey(uid);
    final localMaps = _decodeList(prefs.getStringList(key) ?? []);

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!
            .collection('users')
            .doc(uid)
            .collection('activityCompletions')
            .limit(200)
            .get();

        final byId = <String, Map<String, dynamic>>{};
        for (final doc in snap.docs) {
          final m = Map<String, dynamic>.from(_toJsonSafe(doc.data()) as Map);
          m['id'] = m['id']?.toString() ?? doc.id;
          byId[m['id'].toString()] = m;
        }
        for (final local in localMaps) {
          final id = local['id']?.toString();
          if (id != null && id.isNotEmpty) {
            byId.putIfAbsent(id, () => local);
          }
        }

        final merged = byId.values.toList()
          ..sort((a, b) => _parseDateTime(b['completedAt']).compareTo(_parseDateTime(a['completedAt'])));
        await prefs.setStringList(key, merged.map((m) => jsonEncode(m)).toList());
        return merged;
      } catch (_) {}
    }

    return localMaps;
  }

  static Future<void> clearActivityCompletions(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(activityCompletionsKey(uid));
    await prefs.remove(activityPreferencesKey(uid));

    if (_canSyncCloud(uid)) {
      try {
        final col = _db!.collection('users').doc(uid).collection('activityCompletions');
        final snap = await col.get();
        final batch = _db!.batch();
        for (final doc in snap.docs) {
          batch.delete(doc.reference);
        }
        batch.delete(_db!.doc('users/$uid/activityPreferences/summary'));
        await batch.commit();
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------------------
  // 4. MOOD ENTRIES (users/{uid}/moodCheckIns/{entryId})
  // ---------------------------------------------------------------------------

  static MoodEntry _moodFromAnyMap(Map<String, dynamic> map, String fallbackUid) {
    final rawTags = map['emotionTags'] ?? map['selectedTags'];
    return MoodEntry(
      id: map['id']?.toString() ?? '',
      userId: map['userId']?.toString() ?? fallbackUid,
      mood: map['mood']?.toString() ?? 'Calm',
      intensity: (map['intensity'] as num?)?.toInt() ?? 5,
      stressLevel: (map['stressLevel'] as num?)?.toInt(),
      notes: (map['notes'] ?? map['privateNote'])?.toString(),
      emotionTags: (rawTags is List) ? rawTags.map((e) => e.toString()).toList() : const [],
      timestamp: _parseDateTime(map['timestamp'] ?? map['createdAt']),
    );
  }

  static Future<void> saveMoodEntry(String uid, MoodEntry entry) async {
    final prefs = await SharedPreferences.getInstance();
    final key = moodCollectionKey(uid);
    final entries = _decodeList(prefs.getStringList(key) ?? []);
    entries.removeWhere((m) => m['id'] == entry.id);

    final entryMap = entry.toMap();
    entries.insert(0, entryMap);
    await prefs.setStringList(key, entries.map((e) => jsonEncode(e)).toList());

    final cloudPayload = {
      ...entryMap,
      'selectedTags': entry.emotionTags,
      'privateNote': entry.notes ?? '',
      'localDateString': entry.timestamp.toIso8601String().substring(0, 10),
      'createdAt': entry.timestamp.toIso8601String(),
    };
    await _syncDocToCloud(uid, subPath: 'moodCheckIns', docId: entry.id, data: cloudPayload);
  }

  static List<MoodEntry> _dedupeAndSortMoods(Iterable<MoodEntry> raw) {
    final byId = <String, MoodEntry>{};
    for (final entry in raw) {
      if (entry.id.isNotEmpty) {
        byId[entry.id] = entry;
      }
    }
    return byId.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  static Future<List<MoodEntry>> _getQueuedPendingMoods(
    SharedPreferences prefs,
    String uid,
  ) async {
    if (_isLocalOnlyUser(uid)) return const [];
    final raw = prefs.getString(pendingQueueKey(uid));
    if (raw == null || raw.isEmpty) return const [];
    try {
      final queue = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final pendingMoods = <MoodEntry>[];
      for (final opRaw in queue.values) {
        if (opRaw is! Map) continue;
        if (opRaw['subPath']?.toString() != 'moodCheckIns') continue;
        final data = opRaw['data'];
        if (data is Map) {
          final map = Map<String, dynamic>.from(data);
          final docId = opRaw['docId']?.toString() ?? '';
          if ((map['id']?.toString().isEmpty ?? true) && docId.isNotEmpty) {
            map['id'] = docId;
          }
          final parsed = _moodFromAnyMap(map, uid);
          if (parsed.id.isNotEmpty) pendingMoods.add(parsed);
        }
      }
      return pendingMoods;
    } catch (_) {
      return const [];
    }
  }

  static Future<List<MoodEntry>> getMoodEntries(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final key = moodCollectionKey(uid);
    final localMaps = _decodeList(prefs.getStringList(key) ?? []);
    final pendingOfflineMoods = await _getQueuedPendingMoods(prefs, uid);
    final localEntries = _dedupeAndSortMoods([
      ...localMaps.map((m) => _moodFromAnyMap(m, uid)),
      ...pendingOfflineMoods,
    ]);

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!
            .collection('users')
            .doc(uid)
            .collection('moodCheckIns')
            .get()
            .timeout(const Duration(seconds: 6));

        final byId = <String, MoodEntry>{};
        for (final doc in snap.docs) {
          final raw = Map<String, dynamic>.from(_toJsonSafe(doc.data()) as Map);
          raw['id'] = raw['id']?.toString().isNotEmpty == true ? raw['id'] : doc.id;
          final parsed = _moodFromAnyMap(raw, uid);
          if (parsed.id.isNotEmpty) {
            byId[parsed.id] = parsed;
          }
        }

        // Preserve any locally created entries not yet fetched from cloud
        for (final local in localEntries) {
          if (local.id.isNotEmpty) {
            byId.putIfAbsent(local.id, () => local);
          }
        }

        final merged = _dedupeAndSortMoods(byId.values);
        await prefs.setStringList(
          key,
          merged.map((e) => jsonEncode(e.toMap())).toList(),
        );
        return merged;
      } catch (_) {}
    }

    // Seed sample demo entries strictly for the built-in demo user only
    if (localEntries.isEmpty && uid == 'demo_user_001') {
      final demoEntries = MoodEntry.demoMoods(uid);
      await prefs.setStringList(
        key,
        demoEntries.map((e) => jsonEncode(e.toMap())).toList(),
      );
      return demoEntries;
    }

    return localEntries;
  }

  static Future<void> deleteMoodEntry(String uid, String entryId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = moodCollectionKey(uid);
    final entries = _decodeList(prefs.getStringList(key) ?? []);
    entries.removeWhere((m) => m['id'] == entryId);
    await prefs.setStringList(key, entries.map((e) => jsonEncode(e)).toList());
    await _removePendingOp(uid, subPath: 'moodCheckIns', docId: entryId);

    if (_canSyncCloud(uid)) {
      try {
        await _db!.doc('users/$uid/moodCheckIns/$entryId').delete();
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------------------
  // 5. DIGITAL TWIN PROGRESS (users/{uid}/digitalTwin/state)
  // ---------------------------------------------------------------------------

  static Future<void> saveDigitalTwinState(String uid, Map<String, dynamic> stateMap) async {
    final prefs = await SharedPreferences.getInstance();
    final sanitized = Map<String, dynamic>.from(_toJsonSafe(stateMap) as Map);
    sanitized['userId'] = uid;
    sanitized['updatedAt'] = DateTime.now().toIso8601String();
    await prefs.setString(digitalTwinKey(uid), jsonEncode(sanitized));
    await _syncDocToCloud(uid, subPath: 'digitalTwin', docId: 'state', data: sanitized);
  }

  static Future<Map<String, dynamic>?> getDigitalTwinState(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(digitalTwinKey(uid));
    Map<String, dynamic>? localMap;
    if (raw != null && raw.isNotEmpty) {
      try {
        localMap = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {}
    }

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!.doc('users/$uid/digitalTwin/state').get();
        if (snap.exists && snap.data() != null) {
          final cloudMap = Map<String, dynamic>.from(_toJsonSafe(snap.data()!) as Map);
          await prefs.setString(digitalTwinKey(uid), jsonEncode(cloudMap));
          return cloudMap;
        } else if (localMap != null) {
          await _syncDocToCloud(uid, subPath: 'digitalTwin', docId: 'state', data: localMap);
        }
      } catch (_) {}
    }

    return localMap;
  }

  // ---------------------------------------------------------------------------
  // 6. WEARABLE READINGS & DEVICE CONNECTIONS
  //    (users/{uid}/biosignals/{id}, users/{uid}/device_connections/{deviceId})
  // ---------------------------------------------------------------------------

  static Future<void> saveSensorReading(String uid, SensorData reading) async {
    final prefs = await SharedPreferences.getInstance();
    final key = sensorCollectionKey(uid);
    final readingId =
        'reading_${reading.timestamp.millisecondsSinceEpoch}_${reading.isSimulated ? 'sim' : 'ble'}';
    final map = {
      ...reading.toMap(),
      'id': readingId,
      'hr': reading.heartRate,
      'skinTemp': reading.skinTemperature,
      'createdAt': reading.timestamp.toIso8601String(),
    };

    final list = _decodeList(prefs.getStringList(key) ?? []);
    list.removeWhere((m) => m['id'] == readingId);
    list.insert(0, map);
    if (list.length > 100) {
      list.removeRange(100, list.length);
    }
    await prefs.setStringList(key, list.map((e) => jsonEncode(e)).toList());

    await _syncDocToCloud(uid, subPath: 'biosignals', docId: readingId, data: map);
  }

  static Future<List<SensorData>> getRecentSensorReadings(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final key = sensorCollectionKey(uid);
    final localMaps = _decodeList(prefs.getStringList(key) ?? []);

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!
            .collection('users')
            .doc(uid)
            .collection('biosignals')
            .limit(100)
            .get();

        final byId = <String, Map<String, dynamic>>{};
        for (final doc in snap.docs) {
          final m = Map<String, dynamic>.from(_toJsonSafe(doc.data()) as Map);
          m['id'] = m['id']?.toString() ?? doc.id;
          m['heartRate'] ??= m['hr'];
          m['skinTemperature'] ??= m['skinTemp'];
          m['timestamp'] ??= m['createdAt'];
          byId[m['id'].toString()] = m;
        }
        for (final local in localMaps) {
          final id = local['id']?.toString() ??
              'reading_${_parseDateTime(local['timestamp']).millisecondsSinceEpoch}';
          byId.putIfAbsent(id, () => local);
        }

        final merged = byId.values.toList()
          ..sort((a, b) => _parseDateTime(b['timestamp']).compareTo(_parseDateTime(a['timestamp'])));
        await prefs.setStringList(key, merged.map((m) => jsonEncode(m)).toList());
        return merged.map((m) => SensorData.fromMap(m)).toList();
      } catch (_) {}
    }

    return localMaps.map((m) => SensorData.fromMap(m)).toList();
  }

  static Future<void> saveDeviceConnection(
    String uid, {
    required String deviceId,
    required String deviceName,
    required int rssi,
    required bool connected,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final safeId = deviceId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final record = {
      'id': deviceId,
      'docId': safeId,
      'name': deviceName,
      'rssi': rssi,
      'connected': connected,
      'type': 'ble_gatt',
      'updatedAt': DateTime.now().toIso8601String(),
    };

    final key = deviceCollectionKey(uid);
    final list = _decodeList(prefs.getStringList(key) ?? []);
    list.removeWhere((d) => d['id'] == deviceId || d['docId'] == safeId);
    list.insert(0, record);
    await prefs.setStringList(key, list.map((e) => jsonEncode(e)).toList());

    await _syncDocToCloud(uid, subPath: 'device_connections', docId: safeId, data: record);
  }

  static Future<List<Map<String, dynamic>>> getDeviceConnections(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final key = deviceCollectionKey(uid);
    final localMaps = _decodeList(prefs.getStringList(key) ?? []);

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!
            .collection('users')
            .doc(uid)
            .collection('device_connections')
            .get();
        final byId = <String, Map<String, dynamic>>{};
        for (final doc in snap.docs) {
          final m = Map<String, dynamic>.from(_toJsonSafe(doc.data()) as Map);
          byId[doc.id] = m;
        }
        for (final local in localMaps) {
          final id = local['docId']?.toString() ?? local['id']?.toString() ?? '';
          if (id.isNotEmpty) byId.putIfAbsent(id, () => local);
        }
        final merged = byId.values.toList();
        await prefs.setStringList(key, merged.map((m) => jsonEncode(m)).toList());
        return merged;
      } catch (_) {}
    }

    return localMaps;
  }

  // ---------------------------------------------------------------------------
  // 7. MINDY CHAT SESSIONS & MESSAGES
  //    (users/{uid}/mindySessions/{sessionId}/messages/{messageId})
  // ---------------------------------------------------------------------------

  static Future<void> saveChatMessage(
    String uid,
    ChatMessage message, {
    String sessionId = 'default',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = chatCollectionKey(uid, sessionId);
    final messages = _decodeList(prefs.getStringList(key) ?? []);
    messages.removeWhere((m) => m['id'] == message.id);
    messages.add(message.toMap());
    await prefs.setStringList(key, messages.map((e) => jsonEncode(e)).toList());

    final msgPayload = {
      ...message.toMap(),
      'sender': message.isUser ? 'user' : 'assistant',
    };
    await _syncDocToCloud(
      uid,
      subPath: 'mindySessions/$sessionId/messages',
      docId: message.id,
      data: msgPayload,
    );

    final snippet = message.text.length > 60
        ? '${message.text.substring(0, 57)}...'
        : message.text;
    await _syncDocToCloud(
      uid,
      subPath: 'mindySessions',
      docId: sessionId,
      data: {
        'id': sessionId,
        'title': 'Mindy Wellness Conversation',
        'language': _mapLangShort(message.language),
        'lastMessageSnippet': snippet,
        'messageCount': messages.length,
        'updatedAt': DateTime.now().toIso8601String(),
      },
    );
  }

  static Future<List<ChatMessage>> getChatMessages(
    String uid, {
    String sessionId = 'default',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = chatCollectionKey(uid, sessionId);
    final localMsgs =
        _decodeList(prefs.getStringList(key) ?? []).map((m) => ChatMessage.fromMap(m)).toList();

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!
            .collection('users')
            .doc(uid)
            .collection('mindySessions')
            .doc(sessionId)
            .collection('messages')
            .limit(100)
            .get();

        final byId = <String, ChatMessage>{};
        for (final doc in snap.docs) {
          final m = Map<String, dynamic>.from(_toJsonSafe(doc.data()) as Map);
          m['id'] = m['id']?.toString() ?? doc.id;
          if (!m.containsKey('isUser') && m['sender'] != null) {
            m['isUser'] = m['sender'] == 'user';
          }
          final msg = ChatMessage.fromMap(m);
          if (msg.id.isNotEmpty) byId[msg.id] = msg;
        }
        for (final local in localMsgs) {
          if (local.id.isNotEmpty) {
            byId.putIfAbsent(local.id, () => local);
          }
        }

        final merged = byId.values.toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
        await prefs.setStringList(
          key,
          merged.map((m) => jsonEncode(m.toMap())).toList(),
        );
        return merged;
      } catch (_) {}
    }

    localMsgs.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return localMsgs;
  }

  static Future<void> clearChatHistory(
    String uid, {
    String sessionId = 'default',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(chatCollectionKey(uid, sessionId));

    if (_canSyncCloud(uid)) {
      try {
        final msgCol = _db!
            .collection('users')
            .doc(uid)
            .collection('mindySessions')
            .doc(sessionId)
            .collection('messages');
        final snap = await msgCol.get();
        final batch = _db!.batch();
        for (final doc in snap.docs) {
          batch.delete(doc.reference);
        }
        batch.delete(_db!.doc('users/$uid/mindySessions/$sessionId'));
        await batch.commit();
      } catch (_) {}
    }
  }

  static Future<void> clearChatMessages(String uid) => clearChatHistory(uid);

  // ---------------------------------------------------------------------------
  // 8. WELLNESS REPORTS (users/{uid}/progressReports/{reportType})
  // ---------------------------------------------------------------------------

  static Future<void> saveWellnessReport(
    String uid,
    String reportType,
    Map<String, dynamic> reportMap,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final safeType = reportType.toLowerCase();
    final payload = {
      ...Map<String, dynamic>.from(_toJsonSafe(reportMap) as Map),
      'updatedAt': DateTime.now().toIso8601String(),
    };
    await prefs.setString(reportCollectionKey(uid, safeType), jsonEncode(payload));
    await _syncDocToCloud(uid, subPath: 'progressReports', docId: safeType, data: payload);
  }

  static Future<Map<String, dynamic>?> getWellnessReport(
    String uid,
    String reportType,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final safeType = reportType.toLowerCase();
    final key = reportCollectionKey(uid, safeType);

    Map<String, dynamic>? localMap;
    final raw = prefs.getString(key);
    if (raw != null && raw.isNotEmpty) {
      try {
        localMap = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {}
    }

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!.doc('users/$uid/progressReports/$safeType').get();
        if (snap.exists && snap.data() != null) {
          final cloudMap = Map<String, dynamic>.from(_toJsonSafe(snap.data()!) as Map);
          await prefs.setString(key, jsonEncode(cloudMap));
          return cloudMap;
        }
      } catch (_) {}
    }

    return localMap;
  }

  // ---------------------------------------------------------------------------
  // 9. PRIVATE VIDEO CHECK-INS (users/{uid}/videoCheckIns/{checkinId})
  // ---------------------------------------------------------------------------

  static Future<void> saveVideoCheckin(
    String uid,
    Map<String, dynamic> recordMap,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = videoCheckinsKey(uid);
    final safeMap = Map<String, dynamic>.from(_toJsonSafe(recordMap) as Map);
    final id = safeMap['id']?.toString() ?? '';
    if (id.isEmpty) return;
    safeMap['userId'] = uid;

    final entries = _decodeList(prefs.getStringList(key) ?? []);
    entries.removeWhere((m) => m['id'] == id);
    entries.insert(0, safeMap);
    if (entries.length > 120) {
      entries.removeRange(120, entries.length);
    }
    await prefs.setStringList(key, entries.map((e) => jsonEncode(e)).toList());

    await _syncDocToCloud(
      uid,
      subPath: 'videoCheckIns',
      docId: id,
      data: safeMap,
    );
  }

  static Future<List<Map<String, dynamic>>> getVideoCheckins(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final key = videoCheckinsKey(uid);
    final localMaps = _decodeList(prefs.getStringList(key) ?? []);

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!
            .collection('users')
            .doc(uid)
            .collection('videoCheckIns')
            .limit(120)
            .get();

        final byId = <String, Map<String, dynamic>>{};
        for (final doc in snap.docs) {
          final m = Map<String, dynamic>.from(_toJsonSafe(doc.data()) as Map);
          m['id'] = m['id']?.toString() ?? doc.id;
          byId[m['id'].toString()] = m;
        }
        for (final local in localMaps) {
          final id = local['id']?.toString() ?? '';
          if (id.isNotEmpty) {
            // Preserve localFilePath on this device if already merged
            if (byId.containsKey(id) && local['localFilePath'] != null) {
              byId[id]!['localFilePath'] ??= local['localFilePath'];
            } else {
              byId.putIfAbsent(id, () => local);
            }
          }
        }

        final merged = byId.values.toList()
          ..sort((a, b) =>
              _parseDateTime(b['timestamp']).compareTo(_parseDateTime(a['timestamp'])));
        await prefs.setStringList(key, merged.map((m) => jsonEncode(m)).toList());
        return merged;
      } catch (_) {}
    }

    localMaps.sort((a, b) =>
        _parseDateTime(b['timestamp']).compareTo(_parseDateTime(a['timestamp'])));
    return localMaps;
  }

  static Future<void> deleteVideoCheckin(String uid, String checkinId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = videoCheckinsKey(uid);
    final entries = _decodeList(prefs.getStringList(key) ?? []);
    entries.removeWhere((m) => m['id'] == checkinId);
    await prefs.setStringList(key, entries.map((e) => jsonEncode(e)).toList());

    if (_canSyncCloud(uid)) {
      try {
        await _db!.doc('users/$uid/videoCheckIns/$checkinId').delete();
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------------------
  // 10. GAME PROGRESS & PERSONAL BESTS (users/{uid}/gameProgress/{gameId})
  // ---------------------------------------------------------------------------

  static Future<void> saveGameProgress(
    String uid,
    String gameId,
    Map<String, dynamic> progressMap,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = gameProgressKey(uid);
    Map<String, dynamic> all = {};
    final raw = prefs.getString(key);
    if (raw != null && raw.isNotEmpty) {
      try {
        all = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {}
    }

    final safeMap = Map<String, dynamic>.from(_toJsonSafe(progressMap) as Map);
    safeMap['gameId'] = gameId;
    safeMap['userId'] = uid;
    all[gameId] = safeMap;
    await prefs.setString(key, jsonEncode(all));

    await _syncDocToCloud(
      uid,
      subPath: 'gameProgress',
      docId: gameId,
      data: safeMap,
    );
  }

  static Future<Map<String, Map<String, dynamic>>> getAllGameProgress(
    String uid,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = gameProgressKey(uid);
    final result = <String, Map<String, dynamic>>{};

    final raw = prefs.getString(key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map;
        for (final entry in decoded.entries) {
          if (entry.value is Map) {
            result[entry.key.toString()] =
                Map<String, dynamic>.from(entry.value as Map);
          }
        }
      } catch (_) {}
    }

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap =
            await _db!.collection('users').doc(uid).collection('gameProgress').get();
        for (final doc in snap.docs) {
          final m = Map<String, dynamic>.from(_toJsonSafe(doc.data()) as Map);
          m['gameId'] = m['gameId']?.toString() ?? doc.id;
          result[doc.id] = m;
        }
        await prefs.setString(key, jsonEncode(result));
      } catch (_) {}
    }

    return result;
  }

  // ---------------------------------------------------------------------------
  // 11. PRIVATE JOURNALS, REFRAMES & CLOUD DRAWINGS (PER-UID ISOLATED)
  // ---------------------------------------------------------------------------

  static Future<void> _saveScopedCollectionDoc({
    required String uid,
    required String localKey,
    required String subPath,
    required Map<String, dynamic> recordMap,
    int maxLocal = 200,
  }) async {
    if (uid.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final safeMap = Map<String, dynamic>.from(_toJsonSafe(recordMap) as Map);
    final id = safeMap['id']?.toString() ?? '';
    if (id.isEmpty) return;
    safeMap['userId'] = uid;

    final entries = _decodeList(prefs.getStringList(localKey) ?? []);
    entries.removeWhere((m) => m['id'] == id);
    entries.insert(0, safeMap);
    if (entries.length > maxLocal) {
      entries.removeRange(maxLocal, entries.length);
    }
    await prefs.setStringList(
      localKey,
      entries.map((e) => jsonEncode(e)).toList(),
    );

    await _syncDocToCloud(
      uid,
      subPath: subPath,
      docId: id,
      data: safeMap,
    );
  }

  static Future<List<Map<String, dynamic>>> _getScopedCollectionDocs({
    required String uid,
    required String localKey,
    required String subPath,
    int maxLimit = 200,
  }) async {
    if (uid.trim().isEmpty) return const [];
    final prefs = await SharedPreferences.getInstance();
    final localMaps = _decodeList(prefs.getStringList(localKey) ?? []);
    final pendingDeleted = await _getPendingDeletedIds(uid, subPath);

    if (_canSyncCloud(uid)) {
      await flushPendingSync(uid);
      try {
        final snap = await _db!
            .collection('users')
            .doc(uid)
            .collection(subPath)
            .limit(maxLimit)
            .get();

        final byId = <String, Map<String, dynamic>>{};
        for (final doc in snap.docs) {
          if (pendingDeleted.contains(doc.id)) continue;
          final m = Map<String, dynamic>.from(_toJsonSafe(doc.data()) as Map);
          m['id'] = m['id']?.toString() ?? doc.id;
          m['userId'] = uid;
          byId[m['id'].toString()] = m;
        }
        for (final local in localMaps) {
          final id = local['id']?.toString() ?? '';
          if (id.isEmpty || pendingDeleted.contains(id)) continue;
          final localUpdated = _parseDateTime(local['updatedAt'] ?? local['createdAt']);
          final cloudExisting = byId[id];
          if (cloudExisting == null) {
            byId[id] = {...local, 'userId': uid};
          } else {
            final cloudUpdated = _parseDateTime(
              cloudExisting['updatedAt'] ?? cloudExisting['createdAt'],
            );
            if (localUpdated.isAfter(cloudUpdated)) {
              byId[id] = {...local, 'userId': uid};
            }
          }
        }

        final merged = byId.values.toList()
          ..sort((a, b) =>
              _parseDateTime(b['updatedAt'] ?? b['createdAt']).compareTo(
                _parseDateTime(a['updatedAt'] ?? a['createdAt']),
              ));
        await prefs.setStringList(
          localKey,
          merged.map((m) => jsonEncode(m)).toList(),
        );
        return merged;
      } catch (_) {}
    }

    localMaps.removeWhere(
      (m) => pendingDeleted.contains(m['id']?.toString() ?? ''),
    );
    localMaps.sort((a, b) =>
        _parseDateTime(b['updatedAt'] ?? b['createdAt']).compareTo(
          _parseDateTime(a['updatedAt'] ?? a['createdAt']),
        ));
    return localMaps;
  }

  static Future<void> _deleteScopedCollectionDoc({
    required String uid,
    required String localKey,
    required String subPath,
    required String docId,
  }) async {
    if (uid.trim().isEmpty || docId.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final entries = _decodeList(prefs.getStringList(localKey) ?? []);
    entries.removeWhere((m) => m['id'] == docId);
    await prefs.setStringList(
      localKey,
      entries.map((e) => jsonEncode(e)).toList(),
    );
    await _removePendingOp(uid, subPath: subPath, docId: docId);

    if (_canSyncCloud(uid)) {
      try {
        await _db!.doc('users/$uid/$subPath/$docId').delete();
      } catch (_) {
        await _enqueuePendingDeleteOp(uid, subPath: subPath, docId: docId);
      }
    } else if (!_isLocalOnlyUser(uid)) {
      await _enqueuePendingDeleteOp(uid, subPath: subPath, docId: docId);
    }
  }

  static Future<void> saveJournalEntry(
    String uid,
    Map<String, dynamic> journalMap,
  ) =>
      _saveScopedCollectionDoc(
        uid: uid,
        localKey: journalsCollectionKey(uid),
        subPath: 'journals',
        recordMap: journalMap,
      );

  static Future<List<Map<String, dynamic>>> getJournalEntries(String uid) =>
      _getScopedCollectionDocs(
        uid: uid,
        localKey: journalsCollectionKey(uid),
        subPath: 'journals',
      );

  static Future<void> deleteJournalEntry(String uid, String journalId) =>
      _deleteScopedCollectionDoc(
        uid: uid,
        localKey: journalsCollectionKey(uid),
        subPath: 'journals',
        docId: journalId,
      );

  static Future<void> saveReframeEntry(
    String uid,
    Map<String, dynamic> reframeMap,
  ) =>
      _saveScopedCollectionDoc(
        uid: uid,
        localKey: reframesCollectionKey(uid),
        subPath: 'reframes',
        recordMap: reframeMap,
      );

  static Future<List<Map<String, dynamic>>> getReframeEntries(String uid) =>
      _getScopedCollectionDocs(
        uid: uid,
        localKey: reframesCollectionKey(uid),
        subPath: 'reframes',
      );

  static Future<void> deleteReframeEntry(String uid, String reframeId) =>
      _deleteScopedCollectionDoc(
        uid: uid,
        localKey: reframesCollectionKey(uid),
        subPath: 'reframes',
        docId: reframeId,
      );

  static Future<void> saveCloudDrawing(
    String uid,
    Map<String, dynamic> drawingMap,
  ) =>
      _saveScopedCollectionDoc(
        uid: uid,
        localKey: cloudDrawingsKey(uid),
        subPath: 'cloudDrawings',
        recordMap: drawingMap,
        maxLocal: 60,
      );

  static Future<List<Map<String, dynamic>>> getCloudDrawings(String uid) =>
      _getScopedCollectionDocs(
        uid: uid,
        localKey: cloudDrawingsKey(uid),
        subPath: 'cloudDrawings',
        maxLimit: 60,
      );

  static Future<void> deleteCloudDrawing(String uid, String drawingId) =>
      _deleteScopedCollectionDoc(
        uid: uid,
        localKey: cloudDrawingsKey(uid),
        subPath: 'cloudDrawings',
        docId: drawingId,
      );

  // ---------------------------------------------------------------------------
  // LEGACY LOCAL DATA MIGRATION (PRESERVES PRE-FIREBASE USER RECORDS)
  // ---------------------------------------------------------------------------

  /// Migrates any local SharedPreferences records created before Firebase Auth
  /// integration (matching email's legacy UID or pre-login `default_user` cache)
  /// into `targetUid` and queues/syncs them idempotently to Cloud Firestore.
  static Future<void> migrateLegacyDataToUid({
    required String email,
    required String targetUid,
  }) async {
    if (_isLocalOnlyUser(targetUid)) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(migratedFlagKey(targetUid)) == true) {
      return;
    }

    final cleanEmail = email.trim().toLowerCase();
    final sourceUids = <String>{};

    // Locate any pre-migration local account belonging to the same email
    final profileKeys = prefs.getKeys().where((k) => k.startsWith('user_profile_')).toList();
    for (final pk in profileKeys) {
      final raw = prefs.getString(pk);
      if (raw == null || raw.isEmpty) continue;
      try {
        final map = jsonDecode(raw) as Map;
        if ((map['email']?.toString().toLowerCase() ?? '') == cleanEmail) {
          final candidateUid = map['id']?.toString() ?? pk.substring('user_profile_'.length);
          if (candidateUid != targetUid && candidateUid != 'demo_user_001') {
            sourceUids.add(candidateUid);
          }
        }
      } catch (_) {}
    }

    // Migrate strictly records owned by the same email's pre-Firebase local UID;
    // never absorb anonymous/guest `default_user` buckets into real accounts.
    for (final srcUid in sourceUids) {
      if (srcUid == targetUid) continue;

      // 1. Mood entries
      final srcMoods = _decodeList(prefs.getStringList(moodCollectionKey(srcUid)) ?? []);
      for (final m in srcMoods) {
        final entry = _moodFromAnyMap(m, targetUid).copyWith(userId: targetUid);
        if (entry.id.isNotEmpty) {
          await saveMoodEntry(targetUid, entry);
        }
      }

      // 2. Activity completions
      final srcActs = _decodeList(prefs.getStringList(activityCompletionsKey(srcUid)) ?? []);
      for (final a in srcActs.reversed) {
        await saveActivityCompletion(targetUid, a);
      }

      // 3. Chat messages (skip synthetic welcome greeting)
      final srcChats = _decodeList(prefs.getStringList(chatCollectionKey(srcUid)) ?? []);
      for (final c in srcChats) {
        final msg = ChatMessage.fromMap(c);
        if (msg.id.isNotEmpty && msg.id != 'welcome_1') {
          await saveChatMessage(targetUid, msg);
        }
      }

      // 4. Digital Garden (preserve only if source had custom state)
      final srcGardenRaw = prefs.getString(gardenStateKey(srcUid));
      if (srcGardenRaw != null && srcGardenRaw.isNotEmpty) {
        final existingTargetGarden = prefs.getString(gardenStateKey(targetUid));
        if (existingTargetGarden == null || existingTargetGarden.isEmpty) {
          try {
            final gMap = Map<String, dynamic>.from(jsonDecode(srcGardenRaw) as Map);
            await saveGardenState(targetUid, gMap);
          } catch (_) {}
        }
      }

      // 5. Sensor readings
      final srcSensors = _decodeList(prefs.getStringList(sensorCollectionKey(srcUid)) ?? []);
      for (final s in srcSensors.reversed) {
        final reading = SensorData.fromMap(s);
        if (!reading.isSimulated) {
          await saveSensorReading(targetUid, reading);
        }
      }

      // Clean migrated 'default_user' transient buckets to prevent cross-account leakage
      if (srcUid == 'default_user') {
        await prefs.remove(moodCollectionKey(srcUid));
        await prefs.remove(activityCompletionsKey(srcUid));
        await prefs.remove(activityPreferencesKey(srcUid));
        await prefs.remove(chatCollectionKey(srcUid));
        await prefs.remove(gardenStateKey(srcUid));
        await prefs.remove(sensorCollectionKey(srcUid));
      }
    }

    await prefs.setBool(migratedFlagKey(targetUid), true);
    await flushPendingSync(targetUid);
  }

  static List<Map<String, dynamic>> _decodeList(List<String> encoded) {
    final result = <Map<String, dynamic>>[];
    for (final item in encoded) {
      if (item.trim().isEmpty) continue;
      try {
        result.add(Map<String, dynamic>.from(jsonDecode(item) as Map));
      } catch (_) {}
    }
    return result;
  }
}
