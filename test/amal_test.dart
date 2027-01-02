import 'package:ayah_lock/amal/amal.dart';
import 'package:ayah_lock/amal/duas.dart';
import 'package:ayah_lock/amal/stories.dart';
import 'package:ayah_lock/quran/quran.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the tasbih starts a new round after the goal', () {
    final a = Amal();
    final day = DateTime(2027, 1, 2);
    for (var i = 1; i < 33; i++) {
      expect(a.tap(day), isFalse);
    }
    expect(a.tap(day), isTrue);
    expect(a.count, 33);
    a.tap(day);
    expect(a.count, 1);
    a.undo(day);
    expect(a.count, 0);
    expect(a.todayCount(day), 33);
    expect(a.todayCount(DateTime(2027, 1, 3)), 0); // a new day starts at zero
    expect(a.total, 33);
  });

  test('the record is still there after the app is closed', () async {
    final now = DateTime.now();
    final a = Amal()
      ..tap()
      ..togglePrayer(now, 0)
      ..togglePrayer(now, 4)
      ..togglePrayer(now, 4);
    await Future<void>.delayed(Duration.zero);
    final b = Amal();
    await b.load();
    expect(b.count, a.count);
    expect(b.prayed(now, 0), isTrue);
    expect(b.prayersOn(now), 1);
  });

  test('every dua has its verse', () async {
    for (final (d, v) in await loadDuas()) {
      expect(duaGroups, contains(d.group), reason: d.ref);
      expect(v.arabic, isNotEmpty, reason: d.ref);
      expect(v.texts['bn'], isNotEmpty, reason: d.ref);
    }
  });

  test('every story names its source and opens a real verse', () async {
    final all = await loadStories();
    final surahs = await Quran.surahs();
    expect(all.map((s) => s.id).toSet().length, all.length);
    for (final s in all) {
      expect(storyGroups.keys, contains(s.group), reason: s.id);
      expect(s.source, isNotEmpty, reason: s.id);
      expect(s.text, isNotEmpty, reason: s.id);
      final open = s.open?.split(':').map(int.parse).toList();
      if (open != null) expect(open[1], inInclusiveRange(1, surahs[open[0] - 1].verses), reason: s.id);
    }
  });
}
