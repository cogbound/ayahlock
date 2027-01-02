import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;

import '../data/features.dart';
import '../data/surah_names.dart';
import '../data/verses.dart';
import '../l10n/l10n.dart';

/// The full Quran, read from assets/quran/ (built by tool/build_quran.py).
///
/// The text in those files is exactly as published by Tanzil (Arabic) and
/// QuranEnc (translations). This code never changes a word. It only:
///  * shows the Bismillah of verse 1 as a heading (surahs 2-114, except 9),
///  * hides the "(1)" verse number at the start of English verses (the number
///    is shown in the verse badge), and
///  * draws footnote markers like [1] as small labels.
class Surah {
  final int n;
  final String ar; // Arabic name
  final String enName; // e.g. Al-Mulk
  final String enMeaning; // e.g. The Sovereignty
  final String type; // meccan or medinan
  final int verses;
  const Surah(this.n, this.ar, this.enName, this.enMeaning, this.type, this.verses);

  /// Name and meaning in the app language (Bangla: আল-মুলক · সার্বভৌম কর্তৃত্ব).
  String get name => SurahNames.name(n, L.lang) ?? enName;
  String get meaning => SurahNames.meaning(n, L.lang) ?? enMeaning;

  bool get hasBismillahHeading => n != 1 && n != 9;
}

class QuranVerse {
  final int surah;
  final int n;
  final String arabic; // verse 1 without the Bismillah (shown as a heading instead)
  final String? translation; // null when the source has a known defect here
  final String? notes; // translator's footnotes, verbatim
  final String? defect; // why the translation is not shown
  final String? fallback; // English text shown when there is a defect
  const QuranVerse(this.surah, this.n, this.arabic, this.translation, this.notes, this.defect, this.fallback);

  String get ref => '$surah:$n';
}

class Quran {
  static List<Surah>? _surahs;
  static Map<String, dynamic>? _sources;
  static final _cache = <String, List<String>>{};
  static final _notes = <String, Map<String, String>>{};

  static Future<List<Surah>> surahs() async {
    await SurahNames.load();
    if (_surahs != null) return _surahs!;
    final list = jsonDecode(await rootBundle.loadString('assets/quran/surahs.json')) as List;
    return _surahs = [
      for (final s in list)
        Surah(s['n'] as int, s['ar'] as String, s['name'] as String, s['meaning'] as String,
            s['type'] as String, s['verses'] as int),
    ];
  }

  static Future<Map<String, dynamic>> sources() async =>
      _sources ??= jsonDecode(await rootBundle.loadString('assets/quran/sources.json')) as Map<String, dynamic>;

  static Future<List<String>> _texts(String lang, int surah) async {
    final key = '$lang/$surah';
    final hit = _cache[key];
    if (hit != null) return hit;
    final list = (jsonDecode(await rootBundle.loadString('assets/quran/$key.json')) as List).cast<String>();
    if (_cache.length > 40) _cache.remove(_cache.keys.first);
    return _cache[key] = list;
  }

  static Future<Map<String, String>> _notesFor(String lang, int surah) async {
    if (!translatorNotesEnabled) return const {};
    final key = '$lang/$surah';
    final hit = _notes[key];
    if (hit != null) return hit;
    Map<String, String> m;
    try {
      m = Map<String, String>.from(
          jsonDecode(await rootBundle.loadString('assets/quran/notes/$key.json')) as Map);
    } catch (_) {
      m = const {}; // this surah has no footnotes in this translation
    }
    if (_notes.length > 20) _notes.remove(_notes.keys.first);
    return _notes[key] = m;
  }

  /// The Arabic exactly as stored, minus the Bismillah words at the start of
  /// verse 1 (the build script checks those four words are the Bismillah).
  static String _arabicForDisplay(int surah, int verse, String text) {
    if (verse != 1 || surah == 1 || surah == 9) return text;
    final words = text.split(' ');
    return words.skip(4).join(' ');
  }

  /// The Bismillah heading, taken from verse 1:1 (never typed by hand).
  static Future<String> bismillah() async => (await _texts('ar', 1)).first;

  /// [lang] is a translation language (en, bn, hi, ur) or null for Arabic only.
  static Future<List<QuranVerse>> surah(int n, String? lang) async {
    final ar = await _texts('ar', n);
    final tr = lang == null ? null : await _texts(lang, n);
    final notes = lang == null ? const <String, String>{} : await _notesFor(lang, n);
    final defects = lang == null ? const {} : await _defects(lang);
    final en = defects.isEmpty ? null : await _texts('en', n);
    return [
      for (var i = 0; i < ar.length; i++)
        () {
          final d = defects['$n:${i + 1}'] as String?;
          final String? text = (d == null && tr != null) ? tr[i] : null;
          return QuranVerse(
            n,
            i + 1,
            _arabicForDisplay(n, i + 1, ar[i]),
            text,
            d == null ? notes['${i + 1}'] : null,
            d,
            d == null ? null : en![i],
          );
        }(),
    ];
  }

  static Future<Map<String, dynamic>> _defects(String lang) async {
    final all = (await sources())['knownDefects'] as Map<String, dynamic>;
    return (all[lang] as Map<String, dynamic>?) ?? const {};
  }

  /// A verse as a [Verse] for favorites, pinning, the lock screen and sharing:
  /// Arabic and all translations, without footnote markers.
  static Future<Verse> asVerse(int surah, int verse) async {
    final s = (await surahs())[surah - 1];
    final texts = <String, String>{
      'ar': _arabicForDisplay(surah, verse, (await _texts('ar', surah))[verse - 1]),
    };
    for (final lang in languages.keys) {
      if ((await _defects(lang)).containsKey('$surah:$verse')) continue; // falls back to English
      texts[lang] = plainTranslation((await _texts(lang, surah))[verse - 1]);
    }
    return Verse(ref: '$surah:$verse', surah: s.enName, theme: 'quran', texts: texts);
  }

  /// Simple search: "67", "67:3", a surah name, or words in the translation.
  static Future<List<SearchHit>> search(String query, String lang, {int limit = 60}) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final all = await surahs();
    final ref = RegExp(r'^(\d{1,3})\s*[:.\s]\s*(\d{1,3})$').firstMatch(q);
    if (ref != null) {
      final s = int.parse(ref[1]!), v = int.parse(ref[2]!);
      if (s >= 1 && s <= 114 && v >= 1 && v <= all[s - 1].verses) return [SearchHit(all[s - 1], v, null)];
      return [];
    }
    final number = int.tryParse(q);
    if (number != null) {
      return number >= 1 && number <= 114 ? [SearchHit(all[number - 1], null, null)] : [];
    }

    final lower = _fold(q);
    final hits = <SearchHit>[
      for (final s in all)
        if (_fold(s.name).contains(lower) ||
            _fold(s.meaning).contains(lower) ||
            _fold(s.enName).contains(lower) ||
            _fold(s.enMeaning).contains(lower) ||
            s.ar.contains(q))
          SearchHit(s, null, null),
    ];
    if (q.length < 3) return hits;
    for (final s in all) {
      final texts = await _texts(lang, s.n);
      for (var i = 0; i < texts.length && hits.length < limit; i++) {
        final plain = plainTranslation(texts[i]);
        final at = _fold(plain).indexOf(lower);
        if (at >= 0) hits.add(SearchHit(s, i + 1, _snippet(plain, at, q.length)));
      }
      if (hits.length >= limit) break;
    }
    return hits;
  }

  static String _fold(String s) => s.toLowerCase().replaceAll(RegExp(r"[-'‘’ʿʾ]"), '');

  static String _snippet(String text, int at, int len) {
    final start = (at - 40).clamp(0, text.length);
    final end = (at + len + 60).clamp(0, text.length);
    return '${start > 0 ? '…' : ''}${text.substring(start, end)}${end < text.length ? '…' : ''}';
  }
}

/// A tafsir bundled in assets/quran/tafsir/ (built by tool/build_tafsir.py).
class TafsirInfo {
  final String lang, name, publisher, version;
  const TafsirInfo(this.lang, this.name, this.publisher, this.version);
}

/// One verse's tafsir, exactly as published, and the publisher's notes if any.
class TafsirEntry {
  final String text;
  final String? notes;
  const TafsirEntry(this.text, this.notes);
}

List<List<List<String?>>> _decodeTafsir(String raw) => [
      for (final s in jsonDecode(raw) as List)
        [
          for (final v in s as List) [for (final x in v as List) x as String?]
        ]
    ];

class Tafsir {
  static Map<String, TafsirInfo>? _index;
  static final _data = <String, List<List<List<String?>>>>{};

  static Future<Map<String, TafsirInfo>> index() async {
    final cached = _index;
    if (cached != null) return cached;
    try {
      final m = jsonDecode(await rootBundle.loadString('assets/quran/tafsir/index.json')) as Map<String, dynamic>;
      return _index = m.map((k, v) {
        final j = v as Map<String, dynamic>;
        return MapEntry(k, TafsirInfo(k, j['name'] as String, j['publisher'] as String, j['version'] as String));
      });
    } catch (_) {
      return _index = const {};
    }
  }

  /// The tafsir to show for an app language: in that language, else English, else none.
  static Future<TafsirInfo?> forLanguage(String lang) async {
    if (!tafsirEnabled) return null;
    final idx = await index();
    return idx[lang] ?? idx['en'];
  }

  static Future<TafsirEntry?> entry(String lang, int surah, int verse) async {
    final List<List<List<String?>>> data;
    final cached = _data[lang];
    if (cached != null) {
      data = cached;
    } else {
      final raw = await rootBundle.loadString('assets/quran/tafsir/$lang.json');
      // Large file: decode it off the main thread.
      data = await compute<String, List<List<List<String?>>>>(_decodeTafsir, raw);
      _data[lang] = data;
    }
    if (surah < 1 || surah > data.length) return null;
    final s = data[surah - 1];
    if (verse < 1 || verse > s.length) return null;
    final text = s[verse - 1][0];
    if (text == null || text.trim().isEmpty) return null;
    final notes = s[verse - 1].length > 1 ? s[verse - 1][1] : null;
    return TafsirEntry(text, (notes == null || notes.trim().isEmpty) ? null : notes);
  }
}

class SearchHit {
  final Surah surah;
  final int? verse;
  final String? snippet;
  SearchHit(this.surah, this.verse, this.snippet);
}

final _versePrefix = RegExp(r'^\(\d+\)\s*');
final footnoteMarker = RegExp(r'\[([0-9০-৯٠-٩۰-۹]+)\]');

/// The translation for display: the "(1)" verse number at the start removed.
String displayTranslation(String text) => text.replaceFirst(_versePrefix, '');

/// Without the verse number and footnote markers, for the lock screen and sharing.
String plainTranslation(String text) =>
    displayTranslation(text).replaceAll(RegExp(r'\s*\[[0-9০-৯٠-٩۰-۹]+\]'), '').trim();
