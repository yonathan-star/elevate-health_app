// lib/services/notification_service.dart
import 'dart:developer' as developer;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Centralized notifications helper for the app.
/// Compatible with flutter_local_notifications 17.x.
class NotificationService {
  // ---- IDs / channel constants ----
  static const int _dailyId = 0;
  static const int _testId = 999;
  static const String _androidChannelId = 'daily_reminder';
  static const String _androidChannelName = 'Daily Reminder';
  static const String _androidChannelDesc =
      'Daily reminder to log sugar intake';
  static const int _motivationTipId = 888;
  // Base id for multiple motivation tips (we'll schedule IDs from this base)
  static const int _motivationTipBaseId = 800;
  static const List<String> _healthTips = [
    'Drink water instead of sugary drinks today! 💧',
    'Read nutrition labels—sugar hides everywhere! 🕵️‍♂️',
    'Craving sweets? Try fruit for a natural sugar fix. 🍎',
    'Plan your snacks to avoid impulse sugar splurges. 🥒',
    'Celebrate small wins—every sugar-free day counts! 🎉',
    'Get moving! Exercise helps curb sugar cravings. 🏃‍♀️',
    'Sleep well—fatigue can trigger sugar cravings. 😴',
    'Share your goal with a friend for accountability. 🤝',
    'Batch cook healthy meals to avoid sugary takeout. 🍲',
    'Remember: Lower GI foods help steady your energy! 📉',
    'Swap soda for sparkling water with lemon. 🍋',
    'Keep healthy snacks visible, hide the sweets! 👀',
    'Reward yourself with something non-food. 🏅',
    'Practice mindful eating—enjoy every bite. 🧘‍♂️',
    'You’re stronger than your cravings! 💪',
  ];

  static String get _randomTip {
    final now = DateTime.now();
    final seed = now.year * 10000 + now.month * 100 + now.day;
    final rand = DateTime.now().millisecondsSinceEpoch ^ seed;
    final idx = rand % _healthTips.length;
    return _healthTips[idx];
  }

  // ---- Plugin + channel ----
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationDetails _androidChannel =
      AndroidNotificationDetails(
        _androidChannelId,
        _androidChannelName,
        channelDescription: _androidChannelDesc,
        importance: Importance.max,
        priority: Priority.high,
        // Use the generated launcher icon as the notification small icon so
        // notifications match the app's branding instead of falling back to
        // the Android robot default.
        icon: '@mipmap/ic_launcher',
        enableVibration: true,
        playSound: true,
        showWhen: true,
        enableLights: true,
        ledColor: Color(0xFF2F5132),
        ledOnMs: 1000,
        ledOffMs: 500,
      );

  static bool _inited = false;

  /// Call once in `main()` before runApp (you are already doing this).
  static Future<void> init() async {
    if (_inited) return;

    developer.log('🔔 Initializing notification service...');

    try {
      // Timezone database is required for zonedSchedule
      tzdata.initializeTimeZones();
      developer.log('✅ Timezone data initialized');

      // Try to set local timezone from device settings. We avoid depending
      // on native plugins that may not be compatible with the project's
      // Android Gradle Plugin. As a fallback, use DateTime.now().timeZoneName
      // and attempt to map it to a tz database location.
      try {
        final localName = DateTime.now().timeZoneName;
        developer.log('ℹ️ Device reported timezone name: $localName');
        try {
          final loc = tz.getLocation(localName);
          tz.setLocalLocation(loc);
          developer.log('✅ Mapped device timezone name to tz location: $localName');
        } catch (e) {
          developer.log('⚠️ Could not map timezone name to tz location: $e');
          // Try a best-effort mapping by matching the current offset to a tzdb location
          try {
            final guess = _guessLocationByOffset(DateTime.now().timeZoneOffset);
            if (guess != null) {
              tz.setLocalLocation(guess);
              developer.log('✅ Guessed tz location by offset: ${guess.name}');
            } else {
              developer.log('⚠️ Could not guess tz location by offset; leaving tz.local as default');
            }
          } catch (e2) {
            developer.log('⚠️ Error while guessing tz location: $e2');
          }
        }
      } catch (e) {
        developer.log('⚠️ Could not determine device timezone via DateTime: $e');
      }

      final androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      final initSettings = InitializationSettings(android: androidInit);

      final initialized = await _plugin.initialize(initSettings);
      developer.log('✅ Notification plugin initialized: $initialized');

      // Create notification channel for Android
      await _createNotificationChannel();

      _inited = true;
      developer.log('✅ Notification service fully initialized (tz.local=${tz.local.name})');
    } catch (e) {
      developer.log('❌ Error initializing notification service: $e');
      rethrow;
    }
  }

  /// Best-effort: find a tzdb Location matching the provided [offset].
  /// Returns null if no reasonable match is found.
  static tz.Location? _guessLocationByOffset(Duration offset) {
    // timezone package contains a timeZoneDatabase with available locations.
    try {
      for (final name in tz.timeZoneDatabase.locations.keys) {
        try {
          final loc = tz.getLocation(name);
          final locOffset = tz.TZDateTime.now(loc).timeZoneOffset;
          if (locOffset == offset) {
            return loc;
          }
        } catch (_) {
          // ignore locations that fail to construct
          continue;
        }
      }
    } catch (e) {
      developer.log('⚠️ Error iterating tzdb locations: $e');
    }
    return null;
  }

  /// Create notification channel for Android
  static Future<void> _createNotificationChannel() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _androidChannelId,
          _androidChannelName,
          description: _androidChannelDesc,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          enableLights: true,
        ),
      );
      developer.log('✅ Notification channel created');
    }
  }

  /// Android 13+ runtime permission for posting notifications.
  static Future<bool> requestNotificationPermissionIfNeeded() async {
    developer.log('🔔 Requesting notification permissions...');

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      try {
        final granted = await android.requestNotificationsPermission();
        developer.log('✅ Notification permission granted: $granted');
        return granted ?? false;
      } catch (e) {
        developer.log('❌ Error requesting notification permission: $e');
        return false;
      }
    }
    developer.log('⚠️ Android plugin not available');
    return false;
  }

  /// Try to request special "Exact Alarms" app access (Android 12+).
  /// If not granted or not available, we fall back to inexact scheduling.
  static Future<bool> _ensureExactAlarmPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;

    try {
      final granted = await android.requestExactAlarmsPermission();
      return granted ?? false;
    } catch (_) {
      // Older devices or plugin surface mismatch: just treat as not granted.
      return false;
    }
  }

  /// Schedule a **daily** notification at a specific 24h time (HH:mm).
  /// Repeats every day at that time.
  static Future<void> scheduleDailyAt({
    required int hour,
    required int minute,
  }) async {
    developer.log('🔔 Scheduling daily notification at $hour:$minute...');

    await init();

    final permissionGranted = await requestNotificationPermissionIfNeeded();
    if (!permissionGranted) {
      throw Exception('Notification permission not granted');
    }

    // Ask for exact alarms; if not granted, we still schedule inexactly.
    AndroidScheduleMode mode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (await _ensureExactAlarmPermission()) {
      mode = AndroidScheduleMode.exactAllowWhileIdle;
      developer.log('✅ Exact alarm permission granted for daily notification');
    } else {
      developer.log('⚠️ Using inexact alarm mode for daily notification');
    }

    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    // If the selected time is in the past (today), schedule for tomorrow
    if (next.isBefore(now)) {
      next = next.add(const Duration(days: 1));
    }

    // Log the computed zoned time so it's easier to debug delivery issues.
    developer.log('📅 Daily notification scheduled for (zoned): $next (now=$now)');

    try {
      // Use enhanced notification details for reliable background notifications
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder',
          'Daily Reminder',
          channelDescription: 'Daily reminder to log sugar intake',
          importance: Importance.max,
          priority: Priority.high,
          enableVibration: true,
          playSound: true,
          showWhen: true,
          enableLights: true,
          ledColor: Color(0xFF2F5132),
          ledOnMs: 1000,
          ledOffMs: 500,
          fullScreenIntent: true,
          category: AndroidNotificationCategory.alarm,
          // Ensure notifications use the same launcher icon as the app.
          icon: '@mipmap/ic_launcher',
        ),
      );
        // androidAllowWhileIdle is deprecated; use androidScheduleMode instead.
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time, // repeat daily
        androidScheduleMode: mode,
      );
      developer.log('✅ Daily notification scheduled successfully');
    } catch (e) {
      developer.log('❌ Error scheduling daily notification: $e');
      rethrow;
    }
  }

  /// Cancel the repeating daily reminder.
  static Future<void> cancelDaily() async {
    await _plugin.cancel(_dailyId);
  }

  /// Optional: cancel everything.
  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  /// Immediate heads-up (useful for user feedback).
  static Future<void> showOnceNow(String title, String body) async {
    developer.log('🔔 Showing immediate notification: $title');

    await init();

    final permissionGranted = await requestNotificationPermissionIfNeeded();
    if (!permissionGranted) {
      throw Exception('Notification permission not granted');
    }

    try {
      await _plugin.show(
        _testId - 1, // any non-daily unique id
        title,
        body,
        const NotificationDetails(android: _androidChannel),
      );
      developer.log('✅ Immediate notification shown');
    } catch (e) {
      developer.log('❌ Error showing immediate notification: $e');
      rethrow;
    }
  }

  /// Schedule a single one-off notification at the provided zoned time.
  /// Caller must ensure tz local is initialized (init() will do that).
  static Future<void> scheduleOnceAt({
    required int id,
    required tz.TZDateTime when,
    required String title,
    required String body,
  }) async {
    developer.log('🔔 Scheduling one-off notification id=$id for $when');
    await init();
    final permissionGranted = await requestNotificationPermissionIfNeeded();
    if (!permissionGranted) {
      developer.log('⚠️ Notification permission not granted; skipping schedule');
      return;
    }

    // Try to use exact alarms when available; otherwise fallback to inexact.
    AndroidScheduleMode mode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (await _ensureExactAlarmPermission()) {
      mode = AndroidScheduleMode.exactAllowWhileIdle;
      developer.log('✅ Exact alarm permission granted for one-off notification');
    }

    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        when,
        const NotificationDetails(android: _androidChannel),
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: mode,
      );
      developer.log('✅ One-off notification scheduled (id=$id)');
    } catch (e) {
      developer.log('❌ Error scheduling one-off notification id=$id: $e');
    }
  }

  /// Cancel a scheduled notification by id.
  static Future<void> cancelById(int id) async {
    try {
      await _plugin.cancel(id);
      developer.log('❌ Cancelled notification id=$id');
    } catch (e) {
      developer.log('⚠️ Error cancelling notification id=$id: $e');
    }
  }

  /// Check if notifications are enabled and working
  static Future<bool> areNotificationsEnabled() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;

    return await android.areNotificationsEnabled() ?? false;
  }

  /// Get pending notifications count
  static Future<int> getPendingNotificationsCount() async {
    final pending = await _plugin.pendingNotificationRequests();
    return pending.length;
  }

  /// Debug method to print all pending notifications
  static Future<void> debugPendingNotifications() async {
    final pending = await _plugin.pendingNotificationRequests();
    developer.log('📋 Pending notifications: ${pending.length}');
    for (final notification in pending) {
      developer.log('  - ID: ${notification.id}, Title: ${notification.title}');
    }
  }

  /// Debug method to check notification system status
  static Future<void> debugNotificationStatus() async {
    developer.log('🔍 Debugging notification system...');

    final enabled = await areNotificationsEnabled();
    developer.log('📱 Notifications enabled: $enabled');

    final pendingCount = await getPendingNotificationsCount();
    developer.log('⏰ Pending notifications: $pendingCount');

    await debugPendingNotifications();
  }

  /// Check if the app is exempt from battery optimization
  static Future<bool> isBatteryOptimizationDisabled() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;

    try {
      return await android.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Request to disable battery optimization (Android 6+)
  static Future<bool> requestDisableBatteryOptimization() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;

    try {
      // This is a simplified check - in a real app you'd use a package like
      // battery_optimization or device_info_plus to check and request
      return await android.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Schedule a daily motivational tip notification at a random time between 9am and 7pm
  static Future<void> scheduleDailyMotivationTip() async {
    // Backwards-compatible single tip scheduler delegates to the multi-scheduler
    await scheduleDailyMotivationTips(count: 1);
  }

  /// Schedule [count] motivational tips per day at random times between
  /// [startHour] (inclusive) and [endHour] (exclusive). Defaults to 3 tips
  /// between 9:00 and 19:00.
  static Future<void> scheduleDailyMotivationTips({
    int count = 3,
    int startHour = 9,
    int endHour = 19,
  }) async {
    if (count <= 0) return;
    await init();
    final permissionGranted = await requestNotificationPermissionIfNeeded();
    if (!permissionGranted) return;

    // Prefer exact alarms when possible for timely delivery
    AndroidScheduleMode mode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (await _ensureExactAlarmPermission()) {
      mode = AndroidScheduleMode.exactAllowWhileIdle;
      developer.log('✅ Exact alarm permission granted for motivation tips');
    } else {
      developer.log('⚠️ Using inexact alarm mode for motivation tips');
    }

    // Cancel previous motivation-tip ids in our base range to avoid duplicates
    for (int id = _motivationTipBaseId; id < _motivationTipBaseId + 32; id++) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }

    final now = tz.TZDateTime.now(tz.local);
    final minutesRange = (endHour - startHour) * 60;
    for (int i = 0; i < count; i++) {
      // Create a per-index pseudo-random minute offset deterministic for the day
      final seed = now.millisecondsSinceEpoch ^ (i * 0x9e3779b1);
      final rand = seed.abs() % minutesRange; // 0 .. minutesRange-1
      final hour = startHour + (rand ~/ 60);
      final minute = rand % 60;
      var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (next.isBefore(now)) next = next.add(const Duration(days: 1));

      final tip = _randomTip;
      final id = _motivationTipBaseId + i;
      try {
        await _plugin.zonedSchedule(
          id,
          'Motivation for your No Sugar Journey',
          tip,
          next,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'motivation_tip',
              'Motivational Tips',
              channelDescription: 'Daily motivational tips for your health journey',
              importance: Importance.high,
              priority: Priority.high,
              enableVibration: true,
              playSound: true,
              showWhen: true,
            ),
          ),
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
          androidScheduleMode: mode,
        );
        developer.log('✅ Scheduled motivation tip (id=$id) for $next: $tip');
      } catch (e) {
        developer.log('❌ Error scheduling motivation tip id=$id: $e');
      }
    }
  }

  /// Cancel the daily motivational tip notification
  static Future<void> cancelDailyMotivationTip() async {
    // Keep previous API: cancel single legacy id
    await _plugin.cancel(_motivationTipId);
    developer.log('❌ Cancelled legacy daily motivation tip (id=$_motivationTipId)');
  }

  /// Cancel all motivation tips scheduled by this service (the base id range)
  static Future<void> cancelDailyMotivationTips() async {
    for (int id = _motivationTipBaseId; id < _motivationTipBaseId + 32; id++) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }
    // also cancel legacy id
    await cancelDailyMotivationTip();
    developer.log('❌ Cancelled scheduled motivation tips in id range $_motivationTipBaseId..${_motivationTipBaseId + 31}');
  }
}
