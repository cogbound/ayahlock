import 'dart:typed_data';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/settings.dart';
import '../data/verses.dart';
import '../prayer/prayer_calc.dart';
import '../prayer/prayer_settings.dart';
import '../wallpaper/service.dart' show isAndroidDevice;
import '../l10n/l10n.dart';
import 'ringing.dart';

const _snoozeAction = 'snooze';
const _snoozeMinutes = 10;
const _alarmChannel = 'prayer_alarm';

/// First line of an alarm's payload; MainActivity.kt looks for it too.
const _alarmMark = 'alarm';

/// Alarms with these ids or higher (snoozed, test) are left alone when the
/// other reminders are scheduled again.
const _keepFromId = 900;

/// Runs when Snooze is pressed on a ringing alarm, even if the app is closed,
/// and when the alarm opens the app to fill the screen.
/// (Stop needs no code: Android removes the notification, which ends the ringing.)
@pragma('vm:entry-point')
void onAlarmAction(NotificationResponse r) {
  if (r.actionId == null && (r.payload ?? '').startsWith('$_alarmMark\n')) {
    Notifier.checkRinging();
    return;
  }
  if (r.actionId != _snoozeAction) return;
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  Notifier.snooze(r.payload ?? '');
}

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
      onDidReceiveNotificationResponse: onAlarmAction,
      onDidReceiveBackgroundNotificationResponse: onAlarmAction,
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

  // ---- Alarms ----

  /// Rings with the phone's own alarm sound, at the alarm volume, until it is
  /// stopped or five minutes have passed.
  static Future<void> _ring(int id, DateTime when, String title, String body) async {
    final payload = '$_alarmMark\n$title\n$body\n${L.lang}';
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      payload: payload,
      scheduledDate: tz.TZDateTime.from(when, tz.UTC),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _alarmChannel,
          'Prayer alarms',
          channelDescription: 'Rings like an alarm clock at the prayers you choose',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          sound: const UriAndroidNotificationSound('content://settings/system/alarm_alert'),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          vibrationPattern: Int64List.fromList([0, 800, 600, 800, 600]),
          additionalFlags: Int32List.fromList([4]), // FLAG_INSISTENT: repeat the sound
          ongoing: true,
          autoCancel: false, // a tap opens the alarm page; only Stop ends it
          fullScreenIntent: true, // fills the screen when the phone is locked
          timeoutAfter: const Duration(minutes: 5).inMilliseconds,
          styleInformation: BigTextStyleInformation(body),
          actions: [
            AndroidNotificationAction('stop', t('Stop')),
            AndroidNotificationAction(
                _snoozeAction, t('Snooze {n} min', {'n': localDigits('$_snoozeMinutes')})),
          ],
        ),
      ),
      // The most reliable kind: Android treats it as a real alarm clock.
      androidScheduleMode: await canUseExactAlarms()
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static Future<void> snooze(String payload) async {
    final p = payload.split('\n');
    if (p.length != 4 || p[0] != _alarmMark) return;
    await init();
    L.lang = p[3];
    await _ring(_keepFromId, DateTime.now().add(const Duration(minutes: _snoozeMinutes)), p[1], p[2]);
  }

  // ---- The alarm page ----

  static const _screen = MethodChannel('ayahlock/alarm'); // see MainActivity.kt

  /// Looks whether an alarm rings now, and shows or hides its page.
  static Future<void> checkRinging() async {
    if (!isAndroidDevice) return;
    try {
      await init();
      for (final n in await _plugin.getActiveNotifications()) {
        final id = n.id;
        if (n.channelId != _alarmChannel || id == null) continue;
        ringing.value = RingingAlarm(id, n.title ?? '', n.body ?? '');
        return;
      }
      await _leavePage(); // also when Android reopened the app for an alarm long gone
    } catch (_) {
      // Without this answer the notification itself still has both buttons.
    }
  }

  static Future<void> _leavePage() async {
    await _screen.invokeMethod<void>('done'); // first hide the app behind the lock screen
    ringing.value = null;
  }

  /// Stops the ringing alarm, and with [snoozeIt] rings again in ten minutes.
  static Future<void> stopRinging({bool snoozeIt = false}) async {
    final a = ringing.value;
    if (a == null) return;
    await _plugin.cancel(id: a.id); // the sound ends first, whatever happens next
    try {
      if (snoozeIt) await snooze('$_alarmMark\n${a.title}\n${a.body}\n${L.lang}');
    } finally {
      await _leavePage();
    }
  }

  /// Android 14 and later may ask the user first.
  static Future<bool> canFullScreen() async {
    if (!isAndroidDevice) return true;
    return await _screen.invokeMethod<bool>('canFullScreen') ?? true;
  }

  static Future<void> requestFullScreen() async {
    if (!isAndroidDevice) return;
    await init();
    await _android?.requestFullScreenIntentPermission();
  }

  /// Rings in a few seconds, so people can hear what to expect.
  static Future<void> testAlarm(String title) async {
    if (!isAndroidDevice) return;
    await init();
    await _ring(_keepFromId + 1, DateTime.now().add(const Duration(seconds: 5)), title, t('This is a test alarm.'));
  }

  static Future<void> reschedule(AppSettings s, PrayerSettings p, VerseLibrary lib) async {
    if (!isAndroidDevice) return;
    await init();
    L.lang = s.lang;
    // Only what is still to come, so an alarm that is ringing now keeps ringing.
    for (final n in await _plugin.pendingNotificationRequests()) {
      if (n.id < _keepFromId) await _plugin.cancel(id: n.id);
    }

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
          if (p.alarms[i]) {
            id++;
            final when = e.time.add(Duration(minutes: p.alarmOffsets[i]));
            if (when.isAfter(now)) {
              await _ring(id, when, name,
                  p.alarmOffsets[i] == 0
                      ? t('The prayer time has begun')
                      : t('Prayer time begins at {time}', {'time': formatTime(e.time)}));
            }
            continue;
          }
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
