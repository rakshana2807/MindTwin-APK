import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';

class WellnessReminder {
  final String id;
  final int notificationId;
  final String title;
  final String body;
  final int hour;
  final int minute;
  final String type;
  final bool enabled;

  const WellnessReminder({
    required this.id,
    required this.notificationId,
    required this.title,
    required this.body,
    required this.hour,
    required this.minute,
    required this.type,
    required this.enabled,
  });

  String get formattedTime {
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    final minStr = minute.toString().padLeft(2, '0');
    return '$displayHour:$minStr $period';
  }

  WellnessReminder copyWith({bool? enabled, int? hour, int? minute}) {
    return WellnessReminder(
      id: id,
      notificationId: notificationId,
      title: title,
      body: body,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      type: type,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'notificationId': notificationId,
        'title': title,
        'body': body,
        'hour': hour,
        'minute': minute,
        'type': type,
        'enabled': enabled,
      };

  factory WellnessReminder.fromMap(Map<String, dynamic> map) {
    return WellnessReminder(
      id: map['id']?.toString() ?? 'reminder',
      notificationId: (map['notificationId'] as num?)?.toInt() ?? 1001,
      title: map['title']?.toString() ?? 'MindTwin Reminder',
      body: map['body']?.toString() ?? 'Take a mindful pause today.',
      hour: (map['hour'] as num?)?.toInt() ?? 9,
      minute: (map['minute'] as num?)?.toInt() ?? 0,
      type: map['type']?.toString() ?? 'Wellness Reminder',
      enabled: map['enabled'] as bool? ?? true,
    );
  }
}

class NotificationActionResult {
  final bool success;
  final bool permissionDenied;
  final bool platformUnsupported;
  final String message;

  const NotificationActionResult({
    required this.success,
    this.permissionDenied = false,
    this.platformUnsupported = false,
    required this.message,
  });
}

abstract class NotificationBridge {
  Future<bool> initializeChannel();
  Future<bool> hasNotificationPermission();
  Future<bool> requestNotificationPermission();
  Future<bool> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  });
  Future<bool> cancelReminder(int id);
  Future<bool> cancelAllReminders(List<int> ids);
  Future<bool> showNow({
    required int id,
    required String title,
    required String body,
  });
}

class MethodChannelNotificationBridge implements NotificationBridge {
  static const MethodChannel _channel =
      MethodChannel('com.mindtwin.ai/notifications');

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<bool> initializeChannel() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('initializeChannel') ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> hasNotificationPermission() async {
    if (!_isAndroid) return true;
    try {
      final status = await Permission.notification.status;
      if (status.isGranted || status.isLimited) return true;
      return await _channel
              .invokeMethod<bool>('areSystemNotificationsEnabled') ??
          false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<bool> requestNotificationPermission() async {
    if (!_isAndroid) return true;
    try {
      final status = await Permission.notification.request();
      return status.isGranted || status.isLimited;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('scheduleDailyReminder', {
            'id': id,
            'title': title,
            'body': body,
            'hour': hour,
            'minute': minute,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> cancelReminder(int id) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('cancelReminder', {'id': id}) ??
          false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> cancelAllReminders(List<int> ids) async {
    if (!_isAndroid) return false;
    try {
      return await _channel
              .invokeMethod<bool>('cancelAllReminders', {'ids': ids}) ??
          false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> showNow({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('showNow', {
            'id': id,
            'title': title,
            'body': body,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }
}

class NotificationService {
  static const String _remindersKey = 'mindtwin_notif_reminders_v1';

  static NotificationBridge _bridge = MethodChannelNotificationBridge();

  static void setBridgeForTesting(NotificationBridge bridge) {
    _bridge = bridge;
  }

  static void resetBridge() {
    _bridge = MethodChannelNotificationBridge();
  }

  static List<WellnessReminder> defaultReminders() => const [
        WellnessReminder(
          id: 'mood_daily',
          notificationId: 1001,
          title: 'Daily Mood Check-in',
          body: 'Take 30 seconds to log how you feel and update your Digital Twin.',
          hour: 9,
          minute: 0,
          type: 'Mood Reminder',
          enabled: true,
        ),
        WellnessReminder(
          id: 'mindful_break',
          notificationId: 1002,
          title: 'Mindful Breathing Break',
          body: 'A 2-minute breathing pause can reset stress and sharpen calm focus.',
          hour: 14,
          minute: 30,
          type: 'Activity Reminder',
          enabled: true,
        ),
        WellnessReminder(
          id: 'evening_garden',
          notificationId: 1003,
          title: 'Evening Digital Garden Check-in',
          body: 'Tend to your sanctuary plants and reflect gently before sleep.',
          hour: 20,
          minute: 30,
          type: 'Garden & Wind-Down',
          enabled: false,
        ),
      ];

  static Future<bool> areNotificationsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keyNotificationsEnabled) ?? false;
  }

  static Future<NotificationActionResult> setNotificationsEnabled(
    bool enabled,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final reminders = await getReminders();
    final ids = reminders.map((r) => r.notificationId).toList();

    if (!enabled) {
      await prefs.setBool(AppConstants.keyNotificationsEnabled, false);
      await _bridge.cancelAllReminders(ids);
      return const NotificationActionResult(
        success: true,
        message: 'Wellness notifications turned off and scheduled alarms cancelled.',
      );
    }

    await _bridge.initializeChannel();
    var permitted = await _bridge.hasNotificationPermission();
    if (!permitted) {
      permitted = await _bridge.requestNotificationPermission();
    }

    if (!permitted) {
      await prefs.setBool(AppConstants.keyNotificationsEnabled, false);
      await _bridge.cancelAllReminders(ids);
      return const NotificationActionResult(
        success: false,
        permissionDenied: true,
        message:
            'Notification permission denied. Grant permission in Android Settings to enable reminders.',
      );
    }

    await prefs.setBool(AppConstants.keyNotificationsEnabled, true);
    await _applyReminderSchedules(reminders);

    return const NotificationActionResult(
      success: true,
      message: 'Wellness reminders enabled and scheduled.',
    );
  }

  static Future<List<WellnessReminder>> getReminders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_remindersKey);
    if (raw == null || raw.isEmpty) {
      return defaultReminders();
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      if (list.isEmpty) return defaultReminders();
      return list
          .whereType<Map>()
          .map((m) => WellnessReminder.fromMap(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return defaultReminders();
    }
  }

  static Future<List<WellnessReminder>> setReminderEnabled(
    String id,
    bool enabled,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final reminders = await getReminders();
    final updated = [
      for (final r in reminders) r.id == id ? r.copyWith(enabled: enabled) : r,
    ];
    await prefs.setString(
      _remindersKey,
      jsonEncode(updated.map((r) => r.toMap()).toList()),
    );

    final masterEnabled = await areNotificationsEnabled();
    final target = updated.firstWhere(
      (r) => r.id == id,
      orElse: () => defaultReminders().first,
    );

    if (!enabled || !masterEnabled) {
      await _bridge.cancelReminder(target.notificationId);
    } else if (await _bridge.hasNotificationPermission()) {
      await _bridge.scheduleDailyReminder(
        id: target.notificationId,
        title: target.title,
        body: target.body,
        hour: target.hour,
        minute: target.minute,
      );
    }

    return updated;
  }

  static Future<void> syncSchedules() async {
    final enabled = await areNotificationsEnabled();
    final reminders = await getReminders();
    if (!enabled) {
      await _bridge.cancelAllReminders(
        reminders.map((r) => r.notificationId).toList(),
      );
      return;
    }

    await _bridge.initializeChannel();
    if (await _bridge.hasNotificationPermission()) {
      await _applyReminderSchedules(reminders);
    }
  }

  static Future<NotificationActionResult> sendTestNotification() async {
    final enabled = await areNotificationsEnabled();
    if (!enabled) {
      return const NotificationActionResult(
        success: false,
        message: 'Enable Wellness Notifications first to send a test reminder.',
      );
    }

    await _bridge.initializeChannel();
    final permitted = await _bridge.hasNotificationPermission();
    if (!permitted) {
      return const NotificationActionResult(
        success: false,
        permissionDenied: true,
        message:
            'Notification permission is not granted on this device.',
      );
    }

    final posted = await _bridge.showNow(
      id: 9001,
      title: 'MindTwin AI Wellness Reminder',
      body: 'Notifications are active. Take a deep breath and check in anytime.',
    );

    if (!posted) {
      return const NotificationActionResult(
        success: false,
        platformUnsupported: true,
        message:
            'Reminder preferences saved. System notification alerts are delivered on Android devices.',
      );
    }

    return const NotificationActionResult(
      success: true,
      message: 'Test notification delivered.',
    );
  }

  static Future<void> _applyReminderSchedules(
    List<WellnessReminder> reminders,
  ) async {
    for (final r in reminders) {
      if (r.enabled) {
        await _bridge.scheduleDailyReminder(
          id: r.notificationId,
          title: r.title,
          body: r.body,
          hour: r.hour,
          minute: r.minute,
        );
      } else {
        await _bridge.cancelReminder(r.notificationId);
      }
    }
  }

  static Future<Map<String, dynamic>> exportReminderPreferences() async {
    final enabled = await areNotificationsEnabled();
    final reminders = await getReminders();
    return {
      'notificationsEnabled': enabled,
      'reminders': reminders.map((r) => r.toMap()).toList(),
    };
  }

  static Future<void> restoreUserReminderPreferences(
    Map<String, dynamic>? prefsMap,
  ) async {
    if (prefsMap == null) return;
    final prefs = await SharedPreferences.getInstance();
    final rawEnabled = prefsMap['notificationsEnabled'];
    if (rawEnabled is bool) {
      await prefs.setBool(AppConstants.keyNotificationsEnabled, rawEnabled);
    }
    final rawReminders = prefsMap['reminders'];
    if (rawReminders is List && rawReminders.isNotEmpty) {
      final parsed = rawReminders
          .whereType<Map>()
          .map((m) => WellnessReminder.fromMap(Map<String, dynamic>.from(m)))
          .toList();
      if (parsed.isNotEmpty) {
        await prefs.setString(
          _remindersKey,
          jsonEncode(parsed.map((r) => r.toMap()).toList()),
        );
      }
    }
    await syncSchedules();
  }

  static Future<List<Map<String, String>>> getSampleScheduledReminders() async {
    final reminders = await getReminders();
    return reminders
        .map((r) => {
              'id': r.id,
              'title': r.title,
              'body': r.body,
              'time': r.formattedTime,
              'type': r.type,
              'enabled': r.enabled.toString(),
            })
        .toList();
  }
}
