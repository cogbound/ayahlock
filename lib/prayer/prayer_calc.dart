import 'package:adhan/adhan.dart';
import 'package:hijri/hijri_calendar.dart';

import 'prayer_settings.dart';
import '../l10n/l10n.dart';

const methods = <String, String>{
  'karachi': 'Karachi (Univ. of Islamic Sciences)',
  'muslim_world_league': 'Muslim World League',
  'umm_al_qura': 'Umm al-Qura, Makkah',
  'egyptian': 'Egyptian General Authority',
  'dubai': 'Dubai',
  'qatar': 'Qatar',
  'kuwait': 'Kuwait',
  'singapore': 'Singapore / Malaysia / Indonesia',
  'turkey': 'Turkey (Diyanet)',
  'tehran': 'Tehran',
  'moonsighting_committee': 'Moonsighting Committee',
  'north_america': 'ISNA (North America)',
};

/// The five prayers that can have a reminder or minute adjustment, in order.
const adjustablePrayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

class PrayerEntry {
  final String name;
  final DateTime time;
  const PrayerEntry(this.name, this.time);
  bool get isPrayer => name != 'Sunrise';
}

CalculationMethod _method(String key) => CalculationMethod.values.firstWhere(
      (m) => m.name == key,
      orElse: () => CalculationMethod.karachi,
    );

PrayerTimes _times(PrayerSettings p, DateTime day) {
  final params = _method(p.method).getParameters();
  params.madhab = p.hanafi ? Madhab.hanafi : Madhab.shafi;
  params.adjustments.fajr = p.adjust[0];
  params.adjustments.dhuhr = p.adjust[1];
  params.adjustments.asr = p.adjust[2];
  params.adjustments.maghrib = p.adjust[3];
  params.adjustments.isha = p.adjust[4];
  return PrayerTimes(Coordinates(p.lat!, p.lng!), DateComponents.from(day), params);
}

/// A prayer's time window: from its start until the next one begins.
class PrayerWindow {
  final String name;
  final DateTime start, end;
  const PrayerWindow(this.name, this.start, this.end);

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  /// How much of the window has passed, 0 to 1.
  double progress(DateTime now) {
    final total = end.difference(start).inSeconds;
    if (total <= 0) return 1;
    return (now.difference(start).inSeconds / total).clamp(0.0, 1.0);
  }
}

/// Everything shown for one day.
class PrayerDay {
  final List<PrayerWindow> windows; // Fajr, Dhuhr, Asr, Maghrib, Isha
  final DateTime sunrise, sunset, dhuhr, midnight, lastThird;
  const PrayerDay(this.windows, this.sunrise, this.sunset, this.dhuhr, this.midnight, this.lastThird);
}

PrayerDay prayerDay(PrayerSettings p, DateTime day) {
  final t = _times(p, day);
  final tomorrow = _times(p, day.add(const Duration(days: 1)));
  final night = SunnahTimes(t);
  return PrayerDay(
    [
      PrayerWindow('Fajr', t.fajr.toLocal(), t.sunrise.toLocal()),
      PrayerWindow('Dhuhr', t.dhuhr.toLocal(), t.asr.toLocal()),
      PrayerWindow('Asr', t.asr.toLocal(), t.maghrib.toLocal()),
      PrayerWindow('Maghrib', t.maghrib.toLocal(), t.isha.toLocal()),
      PrayerWindow('Isha', t.isha.toLocal(), tomorrow.fajr.toLocal()),
    ],
    t.sunrise.toLocal(),
    t.maghrib.toLocal(),
    t.dhuhr.toLocal(),
    night.middleOfTheNight.toLocal(),
    night.lastThirdOfTheNight.toLocal(),
  );
}

/// The prayer whose time it is now (null between sunrise and Dhuhr), and the next one.
({PrayerWindow? current, PrayerWindow next}) prayerNow(PrayerSettings p, DateTime now) {
  final today = prayerDay(p, now);
  final w = today.windows;
  if (now.isBefore(w[0].start)) {
    // After midnight, before Fajr: still last night's Isha.
    return (current: prayerDay(p, now.subtract(const Duration(days: 1))).windows[4], next: w[0]);
  }
  for (var i = 0; i < w.length; i++) {
    if (w[i].contains(now)) {
      final next = i < 4 ? w[i + 1] : prayerDay(p, now.add(const Duration(days: 1))).windows[0];
      return (current: w[i], next: next);
    }
  }
  return (current: null, next: w[1]); // between sunrise and Dhuhr
}

String formatDuration(Duration d) {
  if (d.isNegative) d = Duration.zero;
  String two(int n) => n.toString().padLeft(2, '0');
  return localDigits('${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}');
}

/// Fajr, Sunrise, Dhuhr, Asr, Maghrib and Isha for [day], in the phone's time zone.
List<PrayerEntry> prayerTimesFor(PrayerSettings p, DateTime day) {
  final t = _times(p, day);
  return [
    PrayerEntry('Fajr', t.fajr.toLocal()),
    PrayerEntry('Sunrise', t.sunrise.toLocal()),
    PrayerEntry('Dhuhr', t.dhuhr.toLocal()),
    PrayerEntry('Asr', t.asr.toLocal()),
    PrayerEntry('Maghrib', t.maghrib.toLocal()),
    PrayerEntry('Isha', t.isha.toLocal()),
  ];
}

/// The next prayer after [now] (tomorrow's Fajr after Isha).
PrayerEntry nextPrayer(PrayerSettings p, DateTime now) {
  for (final e in prayerTimesFor(p, now)) {
    if (e.isPrayer && e.time.isAfter(now)) return e;
  }
  return prayerTimesFor(p, now.add(const Duration(days: 1))).first;
}


/// Hijri date (Umm al-Qura), shifted by the user's adjustment for local moon sighting.
String hijriDate(DateTime day, int adjust) {
  final h = HijriCalendar.fromDate(day.add(Duration(days: adjust)));
  return localDigits('${h.hDay} ${hijriMonthName(h.hMonth)} ${h.hYear}');
}

/// Hijri day, month and year for [day], with the user's moon-sighting adjustment.
({int day, int month, int year}) hijriOf(DateTime day, int adjust) {
  final h = HijriCalendar.fromDate(day.add(Duration(days: adjust)));
  return (day: h.hDay, month: h.hMonth, year: h.hYear);
}

/// End of Sehri (Fajr) and Iftar (Maghrib), with the user's safety adjustments.
({DateTime sehri, DateTime iftar}) fastingTimes(PrayerSettings p, DateTime day) {
  final t = prayerTimesFor(p, day);
  return (
    sehri: t[0].time.add(Duration(minutes: p.sehriAdjust)),
    iftar: t[4].time.add(Duration(minutes: p.iftarAdjust)),
  );
}

bool isRamadan(DateTime day, int hijriAdjust) => hijriOf(day, hijriAdjust).month == 9;

/// On Fridays, Dhuhr is shown as Jumu'ah.
String displayName(String name, DateTime day) =>
    name == 'Dhuhr' && day.weekday == DateTime.friday ? "Jumu'ah" : name;

String formatTime(DateTime t) => formatClock(t.hour, t.minute);

String formatCountdown(Duration d) {
  final mins = (d.inSeconds / 60).ceil();
  if (mins <= 0) return 'now';
  if (mins < 60) return 'in $mins min';
  final h = mins ~/ 60, m = mins % 60;
  return m == 0 ? 'in $h h' : 'in $h h $m min';
}
