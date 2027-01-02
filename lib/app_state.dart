import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:lock_wallpaper/lock_wallpaper.dart';
import 'package:path_provider/path_provider.dart';

import 'amal/amal.dart';
import 'data/backgrounds.dart' as backgrounds;
import 'data/settings.dart';
import 'data/verses.dart';
import 'notifications/notifier.dart';
import 'notifications/ringing.dart';
import 'premium/premium.dart';
import 'prayer/cities.dart';
import 'prayer/prayer_settings.dart';
import 'wallpaper/renderer.dart';
import 'wallpaper/service.dart';
import 'l10n/l10n.dart';

/// Holds everything the screens show, and saves changes.
class AppState extends ChangeNotifier {
  AppSettings settings = AppSettings();
  PrayerSettings prayer = PrayerSettings();
  final Premium premium = Premium();
  final Amal amal = Amal(); // tasbih and prayer record

  AppState() {
    premium.addListener(notifyListeners);
  }

  bool get isPremium => premium.active;
  VerseLibrary? library;
  List<String> photoCredits = []; // photographers of the bundled photos
  Verse? verse;
  Uint8List? preview;
  bool ready = false;

  ui.Image? _photo;
  String? _photoKey;

  bool get isPinned => settings.pinnedRef != null;
  ui.Image? get photoImage => _photo; // decoded background photo, for sharing
  bool get canSetWallpaper => isAndroidDevice;
  bool isFavorite(String ref) => settings.favorites.contains(ref);

  Future<void> init() async {
    settings = await AppSettings.load();
    prayer = await PrayerSettings.load();
    await amal.load();
    library = await VerseLibrary.load();
    photoCredits = await backgrounds.photoCredits();
    unawaited(premium.init());
    L.lang = settings.lang;
    await _refresh();
    ready = true;
    notifyListeners();
    unawaited(markActive());
    // New users are asked for notification permission in the welcome flow.
    if (settings.onboarded) unawaited(_setUpNotifications());
    if (settings.autoDaily) {
      await WallpaperService.schedule(true);
      unawaited(_applyQuietly());
    }
  }

  /// Keeps a decoded copy of the user's photo for the Today preview.
  Future<void> _loadPhoto() async {
    final key = settings.style == WallStyle.photo ? settings.photoPath : null;
    if (key == _photoKey) return;
    _photo?.dispose();
    _photo = null;
    _photoKey = key;
    if (key != null) {
      _photo = await decodePhoto(await WallpaperService.loadPhoto(settings), targetWidth: 1080);
    }
  }

  Future<void> _refresh() async {
    final lib = library;
    if (lib == null) return;
    await _loadPhoto();
    verse = WallpaperService.currentVerse(settings, lib);
    preview = await renderWallpaper(verse!, settings, 1080, 2340, photo: _photo);
    notifyListeners();
  }

  Future<void> _setUpNotifications() async {
    try {
      await Notifier.requestPermission();
    } catch (_) {}
    await _reschedule();
  }

  Future<void> _reschedule() async {
    final lib = library;
    if (lib == null) return;
    try {
      await Notifier.reschedule(settings, prayer, lib);
    } catch (_) {}
  }

  Future<void> _applyQuietly() async {
    try {
      await WallpaperService.applyIfNeeded();
    } catch (_) {}
  }

  /// Change settings, save them, redraw the preview and update the wallpaper.
  Future<void> update(void Function(AppSettings s) change) async {
    change(settings);
    L.lang = settings.lang;
    await settings.save();
    await _refresh();
    if (settings.autoDaily) unawaited(_applyQuietly());
    unawaited(_reschedule());
  }

  // ---- Welcome flow ----

  Future<void> allowNotifications() => _setUpNotifications();

  Future<void> finishOnboarding() => update((s) => s.onboarded = true);

  Future<void> setAutoDaily(bool on) async {
    await update((s) => s.autoDaily = on);
    await WallpaperService.schedule(on);
  }

  /// Returns null on success, or a message to show.
  Future<String?> setNow() async {
    try {
      await WallpaperService.applyIfNeeded(force: true);
      return null;
    } catch (e) {
      return '${t('Could not set the wallpaper')}: $e';
    }
  }

  Future<void> toggleFavorite(String ref) => update((s) {
        if (!s.favorites.remove(ref)) s.favorites.insert(0, ref);
      });

  Future<void> pin(String ref) => update((s) {
        s.pinnedRef = ref;
        if (!s.favorites.contains(ref)) s.favorites.insert(0, ref);
      });

  Future<void> unpin() => update((s) => s.pinnedRef = null);

  // ---- Quran reader ----

  /// A curated verse, or a Quran verse the user saved from the reader.
  Verse? verseFor(String ref) => library?.byRef(ref) ?? settings.savedVerses[ref];

  void _keep(AppSettings s, Verse v) {
    if (library?.byRef(v.ref) == null) s.savedVerses[v.ref] = v;
  }

  Future<void> toggleFavoriteVerse(Verse v) => update((s) {
        if (!s.favorites.remove(v.ref)) {
          _keep(s, v);
          s.favorites.insert(0, v.ref);
        }
      });

  Future<void> pinVerse(Verse v) => update((s) {
        _keep(s, v);
        s.pinnedRef = v.ref;
        if (!s.favorites.contains(v.ref)) s.favorites.insert(0, v.ref);
      });

  /// Reader settings, bookmarks and reading position: saved without
  /// redrawing the wallpaper.
  Future<void> updateReader(void Function(AppSettings s) change) async {
    change(settings);
    notifyListeners();
    await settings.save();
  }

  /// Live change while a slider is dragged; saved by [updateReader] when released.
  void previewReader(void Function(AppSettings s) change) {
    change(settings);
    notifyListeners();
  }

  /// Counts days in a row the app was opened. Called on start and when the app
  /// comes back to the front. A missed day quietly starts again at 1.
  Future<void> markActive() async {
    final now = DateTime.now();
    final today = dayKey(now);
    if (settings.lastActiveDay == today) return;
    final yesterday = dayKey(DateTime(now.year, now.month, now.day - 1));
    await updateReader((s) {
      s.streakDays = s.lastActiveDay == yesterday ? s.streakDays + 1 : 1;
      s.lastActiveDay = today;
    });
    unawaited(_maybeAskForReview());
  }

  /// Asks for a Play Store rating once, after 7 days in a row: a moment when the
  /// app has clearly been useful. Google decides whether the card actually appears.
  Future<void> _maybeAskForReview() async {
    if (settings.askedReview || settings.streakDays < 7 || !isAndroidDevice || ringing.value != null) return;
    await updateReader((s) => s.askedReview = true);
    try {
      await Future.delayed(const Duration(seconds: 4)); // let the app settle first
      final review = InAppReview.instance;
      if (await review.isAvailable()) await review.requestReview();
    } catch (_) {}
  }

  int get versesReadToday => settings.readDay == dayKey(DateTime.now()) ? settings.readToday : 0;

  Future<void> addVersesRead(int n) async {
    if (n <= 0) return;
    final today = dayKey(DateTime.now());
    await updateReader((s) {
      if (s.readDay != today) {
        s.readDay = today;
        s.readToday = 0;
      }
      s.readToday += n;
    });
  }

  Future<void> setLastRead(String ref) => updateReader((s) => s.lastRead = ref);

  bool isBookmarked(String ref) => settings.bookmarks.contains(ref);

  Future<void> toggleBookmark(String ref) => updateReader((s) {
        if (!s.bookmarks.remove(ref)) s.bookmarks.insert(0, ref);
      });

  Future<void> removeFavorite(String ref) => update((s) {
        s.favorites.remove(ref);
        if (s.pinnedRef == ref) s.pinnedRef = null;
      });

  /// Opens the phone's photo picker. Returns the saved photo's path, or null.
  /// The photo is shrunk to screen size and copied into the app's own folder,
  /// so it never leaves the phone and survives the gallery being cleaned.
  Future<String?> pickPhoto() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1440,
      maxHeight: 3200,
      imageQuality: 90,
    );
    if (x == null) return null;
    if (!isAndroidDevice) return x.path; // Chrome preview: keep for this session only
    final dir = await getApplicationSupportDirectory();
    final path = '${dir.path}/photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await x.saveTo(path);
    return path;
  }

  // ---- Prayer times ----

  Future<void> updatePrayer(void Function(PrayerSettings p) change) async {
    change(prayer);
    await prayer.save();
    notifyListeners();
    unawaited(_reschedule());
  }

  /// Opens Android's "Alarms & reminders" setting, then refreshes reminders.
  Future<void> allowExactAlarms() async {
    try {
      await Notifier.requestExactAlarms();
    } catch (_) {}
    await _reschedule();
    notifyListeners();
  }

  Future<bool> canRingOnTime() async {
    if (!isAndroidDevice) return true;
    try {
      return await Notifier.canUseExactAlarms();
    } catch (_) {
      return false;
    }
  }

  /// Whether an alarm may fill the screen of a locked phone.
  Future<bool> canFillScreen() async {
    if (!isAndroidDevice) return true;
    try {
      return await Notifier.canFullScreen();
    } catch (_) {
      return true; // nothing to ask for
    }
  }

  Future<void> allowFillScreen() async {
    try {
      await Notifier.requestFullScreen();
    } catch (_) {}
  }

  /// Asks for notification permission if needed, then rings in five seconds.
  Future<void> testAlarm(String title) async {
    try {
      await Notifier.requestPermission();
      await Notifier.testAlarm(title);
    } catch (_) {}
  }

  Future<void> chooseCity(City c) {
    final d = defaultsFor(c.country);
    return updatePrayer((p) {
      p
        ..lat = c.lat
        ..lng = c.lng
        ..place = c.name
        ..useGps = false
        ..method = d.method
        ..hanafi = d.hanafi;
    });
  }

  /// Uses the phone's approximate location. Returns null on success, or a message.
  Future<String?> locateWithGps() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return t('Turn on Location in your phone settings, or choose your city.');
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return t('Location permission was not given. You can choose your city instead.');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final first = !prayer.hasLocation;
      final place = await _placeName(pos.latitude, pos.longitude);
      await updatePrayer((p) {
        p
          ..lat = pos.latitude
          ..lng = pos.longitude
          ..place = place
          ..useGps = true;
        // Keep the method the user picked; on first setup the default
        // (Karachi, Hanafi) suits Bangladesh, India and Pakistan.
        if (first) {
          p
            ..method = 'karachi'
            ..hanafi = true;
        }
      });
      return null;
    } catch (e) {
      return t('Could not get your location. Try again, or choose your city.');
    }
  }

  /// Area and town name from the phone (needs internet), e.g. "Mirpur, Dhaka".
  /// Falls back to the closest city in our list.
  Future<String> _placeName(double lat, double lng) async {
    try {
      if (isAndroidDevice) {
        final name = await LockWallpaper.placeName(lat, lng).timeout(const Duration(seconds: 8));
        if (name != null && name.isNotEmpty) return name;
      }
    } catch (_) {}
    return 'Near ${nearestCity(lat, lng).name}';
  }

  /// Saves the editor's choices and removes photos that are no longer used.
  Future<void> saveDesign(AppSettings draft) async {
    await update((s) => s.copyDesignFrom(draft));
    await _cleanupPhotos();
  }

  Future<void> _cleanupPhotos() async {
    if (!isAndroidDevice) return;
    try {
      final dir = await getApplicationSupportDirectory();
      for (final f in dir.listSync()) {
        final name = f.uri.pathSegments.last;
        if (f is File && name.startsWith('photo_') && f.path != settings.photoPath && f.path != settings.myPhotoPath) {
          f.deleteSync();
        }
      }
    } catch (_) {}
  }
}
