import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'model.dart';

final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
bool _ready = false;

/// Инициализация уведомлений. Вызывается один раз при запуске.
Future<void> initNotifications() async {
  if (_ready) return;
  try {
    tzdata.initializeTimeZones();
    final name = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(name));
  } catch (_) {
    // Без часового пояса уведомления уйдут в UTC; остальное работает.
  }
  try {
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ));
    _ready = true;
  } catch (_) {}
}

/// Перепланирует еженедельные напоминания для дней с программой.
/// Каждый день недели — отдельное уведомление с повтором по неделям.
Future<void> scheduleReminders(AppState s) async {
  if (!_ready) return;
  try {
    await _plugin.cancelAll();
    final remind = s.remind;
    if (remind == null) return;

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestNotificationsPermission();
    if (granted == false) return;

    final parts = remind.split(':');
    final hh = int.parse(parts[0]);
    final mm = int.parse(parts[1]);

    for (var i = 0; i < s.sched.length; i++) {
      final idx = s.sched[i];
      if (idx < 0 || idx >= s.days.length) continue;
      final day = s.days[idx];
      await _plugin.zonedSchedule(
        100 + i,
        'Блин блинский',
        'Сегодня: ${day.name}',
        _nextWeekday(i + 1, hh, mm),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'workout_reminders',
            'Напоминания о тренировке',
            channelDescription: 'Напоминание о тренировке в выбранный день',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  } catch (_) {}
}

/// Ближайшая дата с нужным днём недели (1 = понедельник … 7 = воскресенье).
tz.TZDateTime _nextWeekday(int weekday, int hour, int minute) {
  final now = tz.TZDateTime.now(tz.local);
  var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
  while (d.weekday != weekday || !d.isAfter(now)) {
    d = d.add(const Duration(days: 1));
  }
  return d;
}
