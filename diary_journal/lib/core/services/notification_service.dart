import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

class NotificationService {
  NotificationService._();

  static final instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    timezone_data.initializeTimeZones();

    final localTimezone = await FlutterTimezone.getLocalTimezone();

    timezone.setLocalLocation(
      timezone.getLocation(localTimezone),
    );

    const androidSettings = AndroidInitializationSettings(
      '@drawable/app_icon',
    );

    await _plugin.initialize(
      const InitializationSettings(
        android: androidSettings,
      ),
    );

    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  Future<void> schedule({
    required int id,
    required DateTime when,
    required String body,
  }) async {
    await _plugin.zonedSchedule(
      id,
      'Diary reminder',
      body.isEmpty ? 'Time to write in your diary.' : body,
      timezone.TZDateTime.from(when, timezone.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'diary_reminders',
          'Diary reminders',
          channelDescription: 'Reminders for diary entries',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }
}