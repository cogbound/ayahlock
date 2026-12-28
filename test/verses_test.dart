import 'package:ayah_lock/data/verses.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads all curated verses in five languages', () async {
    final lib = await VerseLibrary.load();
    expect(lib.verses.length, 166);
    for (final v in lib.verses) {
      for (final lang in ['ar', 'en', 'bn', 'hi', 'ur']) {
        expect(v.texts[lang], isNotEmpty, reason: '${v.ref} missing $lang');
      }
    }
  });

  test('same verse all day, a different one the next day', () async {
    final lib = await VerseLibrary.load();
    final morning = lib.forDay(DateTime(2026, 10, 25, 6));
    final night = lib.forDay(DateTime(2026, 10, 25, 23));
    final tomorrow = lib.forDay(DateTime(2026, 10, 26, 6));
    expect(morning.ref, night.ref);
    expect(tomorrow.ref, isNot(morning.ref));
  });
}
