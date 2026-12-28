import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Surah names and meanings in each app language.
///
/// English names come from Tanzil's metadata (assets/quran/surahs.json).
/// Bangla comes from assets/quran/surah_names.json. Hindi and Urdu use the
/// English names until a native reader has checked translated lists
/// (drafts are in tool/surah_names_hi_ur_draft.json).
class SurahNames {
  static final _names = <String, List<String>>{};
  static final _meanings = <String, List<String>>{};
  static Future<void>? _loading;

  /// Safe to call many times; loads once.
  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      final base = jsonDecode(await rootBundle.loadString('assets/quran/surahs.json')) as List;
      _names['en'] = [for (final s in base) s['name'] as String];
      _meanings['en'] = [for (final s in base) s['meaning'] as String];
      final local =
          jsonDecode(await rootBundle.loadString('assets/quran/surah_names.json')) as Map<String, dynamic>;
      for (final lang in const ['bn']) {
        final rows = local[lang] as List;
        _names[lang] = [for (final r in rows) (r as List)[0] as String];
        _meanings[lang] = [for (final r in rows) (r as List)[1] as String];
      }
    } catch (_) {
      // Missing data: callers fall back to the English names.
    }
  }

  static String? name(int surah, String lang) => _pick(_names, surah, lang);
  static String? meaning(int surah, String lang) => _pick(_meanings, surah, lang);

  static String? _pick(Map<String, List<String>> m, int surah, String lang) {
    final list = m[lang] ?? m['en'];
    if (list == null || surah < 1 || surah > list.length) return null;
    return list[surah - 1];
  }
}
