import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../data/models/settings.dart';
import '../../data/models/workout.dart';

/// Local notifications: the Swiggy-style nudges.
///
/// Every reminder is a repeating local notification with a **stable id** (see
/// [_Ids]) so rescheduling overwrites rather than duplicating. Nothing here
/// needs a server — a push backend can be layered on later for arena events
/// without touching the call sites.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Notification ids, grouped so a whole category can be cancelled cleanly.
  static const _idDailyMotivation = 100;
  static const _idWeighIn = 101;
  static const _idBreakfast = 110;
  static const _idLunch = 111;
  static const _idDinner = 112;
  static const _idStreakGuard = 120;
  static const _waterBase = 200; // 200..219, one per hourly slot
  static const _workoutBase = 300; // 300..306, one per weekday
  static const _idInstant = 900; // ad-hoc (PR earned, arena overtake)

  static const _channelReminders = AndroidNotificationChannel(
    'gymdiet_reminders',
    'Training & meal reminders',
    description: 'Workout times, meals, water and weigh-ins.',
    importance: Importance.high,
  );

  static const _channelHype = AndroidNotificationChannel(
    'gymdiet_hype',
    'Motivation & arena',
    description: 'Daily motivation, streak alerts and arena updates.',
    importance: Importance.high,
  );

  Future<void> init() async {
    if (_ready) return;

    tzdata.initializeTimeZones();
    // The device's own zone would come from a plugin like flutter_timezone;
    // local time is close enough for reminders and keeps the dep list short.
    tz.setLocalLocation(tz.getLocation(_guessTimeZone()));

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        // payload routes to a screen — wire into the router when you add
        // deep links (e.g. 'workout:ppl_push').
        debugPrint('Notification tapped: ${response.payload}');
      },
    );

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(_channelReminders);
    await android?.createNotificationChannel(_channelHype);

    _ready = true;
  }

  /// Asks for the OS permission. Call this from onboarding, not app start —
  /// a prompt with no context gets denied.
  Future<bool> requestPermission() async {
    await init();
    if (kIsWeb) return false;

    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission() ?? false;
      // Needed on Android 13+ for exact workout-time alarms.
      await android?.requestExactAlarmsPermission();
      return granted;
    }
    if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    }
    return false;
  }

  NotificationDetails _details({bool hype = false}) => NotificationDetails(
        android: AndroidNotificationDetails(
          hype ? _channelHype.id : _channelReminders.id,
          hype ? _channelHype.name : _channelReminders.name,
          channelDescription: hype ? _channelHype.description : _channelReminders.description,
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: const BigTextStyleInformation(''),
        ),
        iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
      );

  /// Rebuilds the entire schedule from [prefs] and the user's routines.
  ///
  /// Cheaper and far less error-prone than diffing: cancel everything we own,
  /// then lay it back down.
  Future<void> rescheduleAll({
    required ReminderPrefs prefs,
    required List<Routine> routines,
    required String motivationLine,
  }) async {
    await init();
    await cancelAll();

    if (prefs.motivationEnabled) {
      await _daily(
        id: _idDailyMotivation,
        hour: prefs.motivationHour,
        title: 'Today',
        body: motivationLine,
        hype: true,
      );
    }

    if (prefs.workoutEnabled) {
      // One reminder per weekday that actually has a routine on it.
      for (var weekday = DateTime.monday; weekday <= DateTime.sunday; weekday++) {
        final today = routines.where((r) => r.weekdays.contains(weekday)).toList();
        if (today.isEmpty) continue;
        await _weekly(
          id: _workoutBase + weekday,
          weekday: weekday,
          hour: prefs.workoutHour,
          minute: prefs.workoutMinute,
          title: '${today.first.name} today',
          body: '${today.first.exercises.length} exercises, about '
              '${today.first.estimatedMinutes} minutes. Let\'s move.',
          payload: 'workout:${today.first.id}',
        );
      }
    }

    if (prefs.mealsEnabled) {
      await _daily(
        id: _idBreakfast,
        hour: prefs.breakfastHour,
        title: 'Breakfast',
        body: 'Log it now while you remember. Protein first.',
        payload: 'diet:breakfast',
      );
      await _daily(
        id: _idLunch,
        hour: prefs.lunchHour,
        title: 'Lunch',
        body: 'Halfway through the day — how are your macros looking?',
        payload: 'diet:lunch',
      );
      await _daily(
        id: _idDinner,
        hour: prefs.dinnerHour,
        title: 'Dinner',
        body: 'Last chance to hit today\'s protein target.',
        payload: 'diet:dinner',
      );
    }

    if (prefs.waterEnabled) {
      var slot = 0;
      for (var h = prefs.waterStartHour;
          h <= prefs.waterEndHour;
          h += prefs.waterEveryHours) {
        await _daily(
          id: _waterBase + slot,
          hour: h,
          title: 'Water',
          body: 'A glass now. It adds up.',
          payload: 'diet:water',
        );
        slot++;
        if (slot > 19) break; // stay inside the reserved id block
      }
    }

    if (prefs.weighInEnabled) {
      await _weekly(
        id: _idWeighIn,
        weekday: prefs.weighInWeekday,
        hour: prefs.weighInHour,
        title: 'Weekly weigh-in',
        body: 'Same time, same conditions. Trends beat single readings.',
        payload: 'progress:weighin',
      );
    }

    if (prefs.streakGuardEnabled) {
      await _daily(
        id: _idStreakGuard,
        hour: 21,
        title: 'Streak check',
        body: 'Nothing logged today yet. Even a short session keeps it alive.',
        hype: true,
        payload: 'home',
      );
    }
  }

  Future<void> _daily({
    required int id,
    required int hour,
    required String title,
    required String body,
    int minute = 0,
    bool hype = false,
    String? payload,
  }) =>
      _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: _nextInstanceOf(hour, minute),
        notificationDetails: _details(hype: hype),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: payload,
      );

  Future<void> _weekly({
    required int id,
    required int weekday,
    required int hour,
    required String title,
    required String body,
    int minute = 0,
    String? payload,
  }) =>
      _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: _nextInstanceOfWeekday(weekday, hour, minute),
        notificationDetails: _details(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: payload,
      );

  /// Fire-and-forget notification for something that just happened —
  /// a PR, someone passing you in the arena, a streak milestone.
  Future<void> notifyNow({
    required String title,
    required String body,
    String? payload,
  }) async {
    await init();
    await _plugin.show(
      id: _idInstant,
      title: title,
      body: body,
      notificationDetails: _details(hype: true),
      payload: payload,
    );
  }

  Future<void> cancelAll() async {
    await init();
    await _plugin.cancelAll();
  }

  tz.TZDateTime _nextInstanceOf(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    return next;
  }

  tz.TZDateTime _nextInstanceOfWeekday(int weekday, int hour, int minute) {
    var next = _nextInstanceOf(hour, minute);
    while (next.weekday != weekday) {
      next = next.add(const Duration(days: 1));
    }
    return next;
  }

  /// Best-effort zone from the device's UTC offset. Swap for the
  /// `flutter_timezone` plugin if you need exact DST behaviour abroad.
  String _guessTimeZone() {
    final offset = DateTime.now().timeZoneOffset;
    return switch (offset.inMinutes) {
      330 => 'Asia/Kolkata',
      0 => 'UTC',
      60 => 'Europe/Paris',
      -300 => 'America/New_York',
      -480 => 'America/Los_Angeles',
      480 => 'Asia/Singapore',
      _ => 'UTC',
    };
  }
}
