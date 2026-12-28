import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/settings.dart';
import '../data/verses.dart';
import '../prayer/prayer_calc.dart';
import '../prayer/prayer_settings.dart';
import '../wallpaper/service.dart' show isAndroidDevice;
import '../l10n/l10n.dart';

/// Daily verse notification and prayer reminders.
///
/// Android only allows a limited number of scheduled alarms and clears them on
/// some phones, so we always schedule just the next 3 days and refresh them
/// whenever the app opens, a setting changes, or the background job runs.
class Notifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    if (!isAndroidDevice || _ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _ready = true;
  }

  /// Asks for permission to show notifications (Android 13+).
  static Future<void> requestPermission() async {
    if (!isAndroidDevice) return;
    await init();
    await _android?.requestNotificationsPermission();
  }

  /// Opens the "Alarms & reminders" setting so prayer reminders arrive on time.
  static Future<void> requestExactAlarms() async {
    if (!isAndroidDevice) return;
    await init();
    await _android?.requestExactAlarmsPermission();
  }

  static Future<bool> canUseExactAlarms() async {
    if (!isAndroidDevice) return false;
    await init();
    return await _android?.canScheduleExactNotifications() ?? false;
  }

  static const _verseDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_verse',
      'Daily verse',
      channelDescription: "Today's verse, once a day",
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  static const _prayerDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'prayer_times',
      'Prayer reminders',
      channelDescription: 'A reminder when each prayer time begins',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
    ),
  );

  static Future<void> reschedule(AppSettings s, PrayerSettings p, VerseLibrary lib) async {
    if (!isAndroidDevice) return;
    await init();
    L.lang = s.lang;
    await _plugin.cancelAll();

    final mode = await canUseExactAlarms()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = DateTime.now();
    var id = 0;

    Future<void> at(DateTime when, String title, String body, NotificationDetails details) async {
      id++;
      if (!when.isAfter(now)) return;
      final android = details.android!;
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when, tz.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            android.channelId,
            android.channelName,
            channelDescription: android.channelDescription,
            importance: android.importance,
            priority: android.priority,
            category: android.category,
            styleInformation: BigTextStyleInformation(body),
          ),
        ),
        androidScheduleMode: mode,
      );
    }

    for (var d = 0; d < 3; d++) {
      final day = DateTime(now.year, now.month, now.day + d);

      if (s.jumuahNotif && day.weekday == DateTime.friday) {
        await at(
          day.add(Duration(minutes: s.jumuahTime)),
          t("Jumu'ah Mubarak"),
          t("Read Surah Al-Kahf today, and send blessings upon the Prophet ﷺ."),
          _verseDetails,
        );
      }

      if (s.verseNotif) {
        final v = lib.forDay(day);
        await at(
          day.add(Duration(minutes: s.verseTime)),
          "${t("Today's verse")} · ${v.label}",
          v.translation(s.lang),
          _verseDetails,
        );
      }

      if (p.hasLocation) {
        final prayers = prayerTimesFor(p, day).where((e) => e.isPrayer).toList();
        for (var i = 0; i < prayers.length && i < p.reminders.length; i++) {
          if (!p.reminders[i]) continue;
          final e = prayers[i];
          final name = t(displayName(e.name, e.time));
          await at(e.time, t('{name} time', {'name': name}),
              t('It is time for {name} · {time}', {'name': name, 'time': formatTime(e.time)}), _prayerDetails);
        }
        if (p.ramadanReminders && isRamadan(day, p.hijriAdjust)) {
          final f = fastingTimes(p, day);
          await at(f.sehri.subtract(const Duration(minutes: 30)), t('Sehri'),
              t('Sehri ends at {time}', {'time': formatTime(f.sehri)}), _prayerDetails);
          await at(f.iftar, t('Iftar time'), t('It is time for Iftar · {time}', {'time': formatTime(f.iftar)}),
              _prayerDetails);
        }
      }
    }
  }
}
