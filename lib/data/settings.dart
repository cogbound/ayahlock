import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'verses.dart';

/// pattern = a drawn theme (see [themeKey]); minimal = the plain theme; photo = a photo background.
enum WallStyle { pattern, minimal, photo }

/// Where the wallpaper is applied: 'lock', 'home' or 'both'.
const targets = <String, String>{'lock': 'Lock', 'home': 'Home', 'both': 'Both'};

class AppSettings {
  String lang;
  bool showArabic;
  WallStyle style;
  String target;
  bool autoDaily;
  String? pinnedRef;
  List<String> favorites;

  // Design (photo and text editor)
  String themeKey; // which drawn theme, e.g. 'emerald', 'night'
  String? photoPath; // the photo in use: the user's own, or 'asset:...' for a bundled one
  String? myPhotoPath; // the user's own photo, kept while trying other backgrounds
  double textPos; // vertical centre of the verse, 0 = top of screen, 1 = bottom
  String align; // 'left', 'center' or 'right'
  double textScale; // 0.7 to 1.5
  double overlay; // darkening over a photo, 0 to 0.8

  // Daily verse notification
  bool verseNotif;
  int verseTime; // minutes after midnight, e.g. 420 = 7:00 AM

  // Friday reminder (Surah Al-Kahf)
  bool jumuahNotif;
  int jumuahTime; // minutes after midnight, e.g. 600 = 10:00 AM

  // First-run welcome flow finished
  bool onboarded;

  // Quran reader
  String? lastRead; // "67:3"
  List<String> bookmarks; // "67:3", newest first
  double quranAr; // Arabic font size
  double quranTr; // translation font size
  bool quranShowTr;
  bool quranNotes; // show translator's footnotes
  String? quranTr2; // second translation (Premium)
  String quranTheme; // 'light', 'sepia' or 'night'

  // Gentle daily habit (never shown as pressure)
  int streakDays; // days in a row the app was opened
  String? lastActiveDay; // dayKey of the last day the app was opened
  int readToday; // verses read in the reader on [readDay]
  String? readDay;
  bool askedReview; // the Play Store rating prompt was shown once

  /// Copies of Quran verses the user favorited or pinned that are not in the
  /// curated list, so the lock screen (which runs in the background) can draw them.
  Map<String, Verse> savedVerses;

  AppSettings({
    this.onboarded = false,
    this.jumuahNotif = true,
    this.jumuahTime = 600,
    this.verseNotif = true,
    this.verseTime = 420,
    this.lang = 'en',
    this.showArabic = true,
    this.style = WallStyle.pattern,
    this.target = 'lock',
    this.autoDaily = true,
    this.pinnedRef,
    List<String>? favorites,
    this.themeKey = 'emerald',
    this.photoPath,
    this.myPhotoPath,
    this.textPos = 0.61,
    this.align = 'center',
    this.textScale = 1.0,
    this.overlay = 0.35,
    this.lastRead,
    List<String>? bookmarks,
    this.quranAr = 28,
    this.quranTr = 16,
    this.quranShowTr = true,
    this.quranNotes = true,
    this.quranTr2,
    this.quranTheme = 'light',
    this.streakDays = 0,
    this.lastActiveDay,
    this.readToday = 0,
    this.readDay,
    this.askedReview = false,
    Map<String, Verse>? savedVerses,
  })  : favorites = favorites ?? [],
        bookmarks = bookmarks ?? [],
        savedVerses = savedVerses ?? {};

  static Map<String, Verse> _decodeVerses(String? raw) {
    if (raw == null) return {};
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return m.map((k, v) => MapEntry(k, Verse.fromJson(v as Map<String, dynamic>)));
    } catch (_) {
      return {};
    }
  }

  /// Drops saved copies that are no longer favorited or pinned.
  void pruneSavedVerses() =>
      savedVerses.removeWhere((ref, _) => ref != pinnedRef && !favorites.contains(ref));

  /// A saved language, or null when the app no longer offers it.
  static String? _offered(String? lang) => languages.containsKey(lang) ? lang : null;

  /// [reload] re-reads from disk; needed in the background task,
  /// which runs separately from the app.
  static Future<AppSettings> load({bool reload = false}) async {
    final p = await SharedPreferences.getInstance();
    if (reload) await p.reload();
    return AppSettings(
      lang: _offered(p.getString('lang')) ?? 'en',
      showArabic: p.getBool('showArabic') ?? true,
      style: WallStyle.values.firstWhere(
        (s) => s.name == p.getString('style'),
        orElse: () => WallStyle.pattern,
      ),
      target: p.getString('target') ?? 'lock',
      autoDaily: p.getBool('autoDaily') ?? true,
      pinnedRef: p.getString('pinnedRef'),
      favorites: p.getStringList('favorites') ?? [],
      themeKey: p.getString('themeKey') ?? 'emerald',
      photoPath: p.getString('photoPath'),
      myPhotoPath: p.getString('myPhotoPath'),
      textPos: p.getDouble('textPos') ?? 0.61,
      align: p.getString('align') ?? 'center',
      textScale: p.getDouble('textScale') ?? 1.0,
      overlay: p.getDouble('overlay') ?? 0.35,
      verseNotif: p.getBool('verseNotif') ?? true,
      verseTime: p.getInt('verseTime') ?? 420,
      onboarded: p.getBool('onboarded') ?? false,
      jumuahNotif: p.getBool('jumuahNotif') ?? true,
      jumuahTime: p.getInt('jumuahTime') ?? 600,
      lastRead: p.getString('lastRead'),
      bookmarks: p.getStringList('bookmarks') ?? [],
      quranAr: p.getDouble('quranAr') ?? 28,
      quranTr: p.getDouble('quranTr') ?? 16,
      quranShowTr: p.getBool('quranShowTr') ?? true,
      quranNotes: p.getBool('quranNotes') ?? true,
      quranTr2: _offered(p.getString('quranTr2')),
      quranTheme: p.getString('quranTheme') ?? 'light',
      streakDays: p.getInt('streakDays') ?? 0,
      lastActiveDay: p.getString('lastActiveDay'),
      readToday: p.getInt('readToday') ?? 0,
      readDay: p.getString('readDay'),
      askedReview: p.getBool('askedReview') ?? false,
      savedVerses: _decodeVerses(p.getString('savedVerses')),
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('lang', lang);
    await p.setBool('showArabic', showArabic);
    await p.setString('style', style.name);
    await p.setString('target', target);
    await p.setBool('autoDaily', autoDaily);
    await _setOrRemove(p, 'pinnedRef', pinnedRef);
    await p.setStringList('favorites', favorites);
    await p.setString('themeKey', themeKey);
    await _setOrRemove(p, 'photoPath', photoPath);
    await _setOrRemove(p, 'myPhotoPath', myPhotoPath);
    await p.setDouble('textPos', textPos);
    await p.setString('align', align);
    await p.setDouble('textScale', textScale);
    await p.setDouble('overlay', overlay);
    await p.setBool('verseNotif', verseNotif);
    await p.setInt('verseTime', verseTime);
    await p.setBool('onboarded', onboarded);
    await p.setBool('jumuahNotif', jumuahNotif);
    await p.setInt('jumuahTime', jumuahTime);
    await _setOrRemove(p, 'lastRead', lastRead);
    await p.setStringList('bookmarks', bookmarks);
    await p.setDouble('quranAr', quranAr);
    await p.setDouble('quranTr', quranTr);
    await p.setBool('quranShowTr', quranShowTr);
    await p.setBool('quranNotes', quranNotes);
    await _setOrRemove(p, 'quranTr2', quranTr2);
    await p.setString('quranTheme', quranTheme);
    await p.setInt('streakDays', streakDays);
    await _setOrRemove(p, 'lastActiveDay', lastActiveDay);
    await p.setInt('readToday', readToday);
    await _setOrRemove(p, 'readDay', readDay);
    await p.setBool('askedReview', askedReview);
    pruneSavedVerses();
    await p.setString('savedVerses', jsonEncode(savedVerses.map((k, v) => MapEntry(k, v.toJson()))));
  }

  static Future<void> _setOrRemove(SharedPreferences p, String key, String? value) =>
      value == null ? p.remove(key) : p.setString(key, value);

  AppSettings copy() => AppSettings(
        lang: lang,
        showArabic: showArabic,
        style: style,
        target: target,
        autoDaily: autoDaily,
        pinnedRef: pinnedRef,
        favorites: List.of(favorites),
        themeKey: themeKey,
        photoPath: photoPath,
        myPhotoPath: myPhotoPath,
        textPos: textPos,
        align: align,
        textScale: textScale,
        overlay: overlay,
        verseNotif: verseNotif,
        verseTime: verseTime,
        onboarded: onboarded,
        jumuahNotif: jumuahNotif,
        jumuahTime: jumuahTime,
        lastRead: lastRead,
        bookmarks: List.of(bookmarks),
        quranAr: quranAr,
        quranTr: quranTr,
        quranShowTr: quranShowTr,
        quranNotes: quranNotes,
        quranTr2: quranTr2,
        quranTheme: quranTheme,
        streakDays: streakDays,
        lastActiveDay: lastActiveDay,
        readToday: readToday,
        readDay: readDay,
        askedReview: askedReview,
        savedVerses: Map.of(savedVerses),
      );

  /// Takes only the design choices from the editor's draft.
  void copyDesignFrom(AppSettings o) {
    style = o.style;
    themeKey = o.themeKey;
    photoPath = o.photoPath;
    myPhotoPath = o.myPhotoPath;
    textPos = o.textPos;
    align = o.align;
    textScale = o.textScale;
    overlay = o.overlay;
  }

  /// Changes whenever something that affects the wallpaper's look changes.
  String signature() => [
        lang,
        showArabic,
        style.name,
        target,
        pinnedRef ?? '',
        themeKey,
        photoPath ?? '',
        textPos.toStringAsFixed(3),
        align,
        textScale.toStringAsFixed(2),
        overlay.toStringAsFixed(2),
      ].join('|');
}
