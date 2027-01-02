import 'package:shared_preferences/shared_preferences.dart';

/// Location and calculation choices for prayer times.
class PrayerSettings {
  double? lat, lng;
  String place;
  bool useGps;
  String method; // key from [methods] in prayer_calc.dart
  bool hanafi; // Asr: Hanafi (later) or Shafi'i (earlier)
  List<int> adjust; // minutes for Fajr, Dhuhr, Asr, Maghrib, Isha
  int hijriAdjust; // -2 to +2 days, to match local moon sighting
  List<bool> reminders; // notification on/off for Fajr, Dhuhr, Asr, Maghrib, Isha
  List<bool> alarms; // ring like an alarm clock instead of a notification
  List<int> alarmOffsets; // minutes from the start of the prayer: -10 is 10 before
  int sehriAdjust; // minutes added to Fajr for the end of Sehri (usually negative, for safety)
  int iftarAdjust; // minutes added to Maghrib for Iftar
  bool ramadanReminders; // Sehri and Iftar notifications during Ramadan

  PrayerSettings({
    this.sehriAdjust = 0,
    this.iftarAdjust = 0,
    this.ramadanReminders = true,
    List<bool>? reminders,
    List<bool>? alarms,
    List<int>? alarmOffsets,
    this.lat,
    this.lng,
    this.place = '',
    this.useGps = false,
    this.method = 'karachi',
    this.hanafi = true,
    List<int>? adjust,
    this.hijriAdjust = 0,
  })  : adjust = adjust ?? [0, 0, 0, 0, 0],
        reminders = reminders ?? [true, true, true, true, true],
        alarms = alarms ?? [false, false, false, false, false],
        alarmOffsets = alarmOffsets ?? [0, 0, 0, 0, 0];

  bool get hasLocation => lat != null && lng != null;

  static Future<PrayerSettings> load({bool reload = false}) async {
    final p = await SharedPreferences.getInstance();
    if (reload) await p.reload();
    final adj = p.getStringList('p_adjust')?.map(int.tryParse).whereType<int>().toList();
    final rem = p.getStringList('p_reminders')?.map((e) => e == '1').toList();
    final al = p.getStringList('p_alarms')?.map((e) => e == '1').toList();
    final off = p.getStringList('p_alarm_offsets')?.map(int.tryParse).whereType<int>().toList();
    return PrayerSettings(
      alarms: al != null && al.length == 5 ? al : null,
      alarmOffsets: off != null && off.length == 5 ? off : null,
      reminders: rem != null && rem.length == 5 ? rem : null,
      sehriAdjust: p.getInt('p_sehri') ?? 0,
      iftarAdjust: p.getInt('p_iftar') ?? 0,
      ramadanReminders: p.getBool('p_ramadan') ?? true,
      lat: p.getDouble('p_lat'),
      lng: p.getDouble('p_lng'),
      place: p.getString('p_place') ?? '',
      useGps: p.getBool('p_gps') ?? false,
      method: p.getString('p_method') ?? 'karachi',
      hanafi: p.getBool('p_hanafi') ?? true,
      adjust: adj != null && adj.length == 5 ? adj : null,
      hijriAdjust: p.getInt('p_hijri') ?? 0,
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    final la = lat, ln = lng;
    if (la != null && ln != null) {
      await p.setDouble('p_lat', la);
      await p.setDouble('p_lng', ln);
    }
    await p.setString('p_place', place);
    await p.setBool('p_gps', useGps);
    await p.setString('p_method', method);
    await p.setBool('p_hanafi', hanafi);
    await p.setStringList('p_adjust', adjust.map((e) => '$e').toList());
    await p.setInt('p_hijri', hijriAdjust);
    await p.setInt('p_sehri', sehriAdjust);
    await p.setInt('p_iftar', iftarAdjust);
    await p.setBool('p_ramadan', ramadanReminders);
    await p.setStringList('p_reminders', reminders.map((e) => e ? '1' : '0').toList());
    await p.setStringList('p_alarms', alarms.map((e) => e ? '1' : '0').toList());
    await p.setStringList('p_alarm_offsets', alarmOffsets.map((e) => '$e').toList());
  }
}
