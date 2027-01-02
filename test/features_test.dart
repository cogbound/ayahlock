import 'package:ayah_lock/data/features.dart';
import 'package:ayah_lock/data/settings.dart';
import 'package:ayah_lock/data/verses.dart';
import 'package:ayah_lock/quran/quran.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no tafsir is offered while it is switched off', () async {
    for (final lang in ['bn', 'en', 'hi', 'ur']) {
      expect(await Tafsir.forLanguage(lang), tafsirEnabled ? isNotNull : isNull, reason: lang);
    }
  });

  test('no footnotes are loaded while they are switched off', () async {
    final verses = await Quran.surah(67, 'bn');
    expect(verses.length, 30);
    expect(verses.any((v) => v.notes != null), translatorNotesEnabled);
  });

  test('Hindi is not offered while it is switched off', () async {
    expect(languages.containsKey('hi'), hindiEnabled);
    // A phone that had Hindi saved goes back to English.
    SharedPreferences.setMockInitialValues({'lang': 'hi', 'quranTr2': 'hi'});
    final s = await AppSettings.load();
    expect(s.lang, hindiEnabled ? 'hi' : 'en');
    expect(s.quranTr2, hindiEnabled ? 'hi' : null);
  });
}
