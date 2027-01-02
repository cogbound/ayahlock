import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../l10n/l10n.dart';
import 'features.dart';
import 'surah_names.dart';

/// Translation languages the user can pick. Arabic is always available.
const languages = <String, String>{
  'en': 'English',
  'bn': 'বাংলা (Bangla)',
  if (hindiEnabled) 'hi': 'हिन्दी (Hindi)',
  'ur': 'اردو (Urdu)',
};

/// Urdu and Arabic are written right to left.
bool isRtl(String lang) => lang == 'ur' || lang == 'ar';

class Verse {
  final String ref; // e.g. "94:5-6"
  final String surah; // e.g. "Ash-Sharh"
  final String theme; // e.g. "patience"
  final Map<String, String> texts; // ar, en, bn, hi, ur

  const Verse({
    required this.ref,
    required this.surah,
    required this.theme,
    required this.texts,
  });

  String get arabic => texts['ar'] ?? '';
  String translation(String lang) => texts[lang] ?? texts['en'] ?? '';
  /// "Ash-Sharh · 94:5–6", with the surah name and digits in the app language.
  String get label {
    final n = int.tryParse(ref.split(':').first);
    final local = n == null ? null : SurahNames.name(n, L.lang);
    return '${local ?? surah} · ${localDigits(ref.replaceAll('-', '–'))}';
  }

  Map<String, dynamic> toJson() => {'ref': ref, 'surah': surah, 'theme': theme, 't': texts};

  factory Verse.fromJson(Map<String, dynamic> j) => Verse(
        ref: j['ref'] as String,
        surah: j['surah'] as String,
        theme: j['theme'] as String,
        texts: Map<String, String>.from(j['t'] as Map),
      );
}

/// The curated verse list bundled in assets/verses.json.
class VerseLibrary {
  final List<Verse> verses;
  final Map<String, String> credits;
  VerseLibrary(this.verses, this.credits);

  static VerseLibrary? _cache;

  static Future<VerseLibrary> load() async {
    await SurahNames.load();
    final cached = _cache;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString('assets/verses.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final list = (j['verses'] as List)
        .map((e) => Verse.fromJson(e as Map<String, dynamic>))
        .toList();
    return _cache = VerseLibrary(list, Map<String, String>.from(j['credits'] as Map));
  }

  Verse? byRef(String ref) {
    for (final v in verses) {
      if (v.ref == ref) return v;
    }
    return null;
  }

  /// Everyone sees the same verse on the same calendar day.
  Verse forDay(DateTime day) => verses[dayNumber(day) % verses.length];
}

int dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(2026, 1, 1)).inDays;

String dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
