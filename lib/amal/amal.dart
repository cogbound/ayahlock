import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/verses.dart' show dayKey;

/// The phrases offered in the tasbih counter. The last one is the user's own.
const zikrKeys = ['SubhanAllah', 'Alhamdulillah', 'Allahu Akbar', 'My own'];

/// The five prayers, in the order of the bits in [Amal.prayersOn].
const prayerKeys = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

/// Tasbih counts and the daily prayer record. Kept only on this phone.
/// It has its own listeners, so a tasbih tap does not redraw the whole app.
class Amal extends ChangeNotifier {
  int zikr = 0; // index in [zikrKeys]
  String ownZikr = '';
  int goal = 33;
  int count = 0; // in the current round
  int total = 0; // all time
  bool vibrate = true;
  String _day = '';
  int _today = 0;
  Map<String, int> _prayers = {}; // dayKey -> one bit for each prayer

  static const _key = 'amal';
  static const _keepDays = 60;

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      zikr = ((j['zikr'] as int?) ?? 0).clamp(0, zikrKeys.length - 1);
      ownZikr = (j['own'] as String?) ?? '';
      goal = ((j['goal'] as int?) ?? 33).clamp(1, 100000);
      count = (j['count'] as int?) ?? 0;
      total = (j['total'] as int?) ?? 0;
      vibrate = (j['vibrate'] as bool?) ?? true;
      _day = (j['day'] as String?) ?? '';
      _today = (j['today'] as int?) ?? 0;
      _prayers = Map<String, int>.from((j['prayers'] as Map?) ?? const {});
    } catch (_) {
      // A damaged record starts again from zero instead of stopping the app.
    }
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _key,
        jsonEncode({
          'zikr': zikr,
          'own': ownZikr,
          'goal': goal,
          'count': count,
          'total': total,
          'vibrate': vibrate,
          'day': _day,
          'today': _today,
          'prayers': _prayers,
        }));
  }

  // ---- Tasbih ----

  int todayCount([DateTime? now]) => _day == dayKey(now ?? DateTime.now()) ? _today : 0;

  /// Adds one. Returns true when this tap completes the goal; the next tap
  /// then starts a new round at 1.
  bool tap([DateTime? now]) {
    _today = todayCount(now) + 1;
    _day = dayKey(now ?? DateTime.now());
    total++;
    count = count >= goal ? 1 : count + 1;
    _save();
    return count == goal;
  }

  void undo([DateTime? now]) {
    if (count == 0) return;
    count--;
    if (total > 0) total--;
    final today = todayCount(now);
    if (today > 0) _today = today - 1;
    _save();
  }

  /// Starts the round again. What was already counted stays in the totals.
  void reset() {
    count = 0;
    _save();
  }

  void setGoal(int g) {
    goal = g.clamp(1, 100000);
    count = 0;
    _save();
  }

  void setZikr(int i, {String? own}) {
    zikr = i;
    if (own != null) ownZikr = own;
    count = 0;
    _save();
  }

  void toggleVibrate() {
    vibrate = !vibrate;
    _save();
  }

  // ---- Prayers ----

  bool prayed(DateTime day, int prayer) => (_prayers[dayKey(day)] ?? 0) & (1 << prayer) != 0;

  int prayersOn(DateTime day) => [for (var i = 0; i < 5; i++) prayed(day, i)].where((x) => x).length;

  void togglePrayer(DateTime day, int prayer) {
    final key = dayKey(day);
    _prayers[key] = (_prayers[key] ?? 0) ^ (1 << prayer);
    // Old days are dropped, so the record never grows without end.
    final today = DateTime.now();
    final keep = {
      key,
      for (var i = -1; i < _keepDays; i++) dayKey(DateTime(today.year, today.month, today.day - i)),
    };
    _prayers.removeWhere((k, v) => v == 0 || !keep.contains(k));
    _save();
  }
}
