import 'package:ayah_lock/l10n/l10n.dart';
import 'package:ayah_lock/prayer/prayer_settings.dart';
import 'package:ayah_lock/widgets/reminder_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('alarms are off for people who already use the app', () async {
    SharedPreferences.setMockInitialValues({
      'p_reminders': ['1', '1', '0', '1', '1'],
    });
    final p = await PrayerSettings.load();
    expect(p.alarms, [false, false, false, false, false]);
    expect(p.reminders[2], false);
  });

  test('alarm choices are kept', () async {
    SharedPreferences.setMockInitialValues({});
    final p = PrayerSettings();
    p.alarms[0] = true;
    p.alarmOffsets[0] = -15;
    await p.save();
    final q = await PrayerSettings.load();
    expect(q.alarms, [true, false, false, false, false]);
    expect(q.alarmOffsets, [-15, 0, 0, 0, 0]);
  });

  test('alarm time in words', () {
    L.lang = 'en';
    expect(offsetLabel(0), 'When the prayer begins');
    expect(offsetLabel(-10), '10 min before');
    expect(offsetLabel(20), '20 min after');
  });
}
