import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lock_wallpaper/lock_wallpaper.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';
import 'package:workmanager/workmanager.dart';

import '../data/settings.dart';
import '../data/verses.dart';
import '../notifications/notifier.dart';
import '../prayer/prayer_settings.dart';
import 'renderer.dart';

const dailyTaskName = 'daily-verse-wallpaper';

/// True only on a real Android phone. False in Chrome, so the app can be
/// previewed there without the wallpaper features.
bool get isAndroidDevice => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Runs in the background every couple of hours. If the day (or a setting)
/// has changed since the last wallpaper, it draws and sets a new one.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      await WallpaperService.applyIfNeeded();
    } catch (_) {
      // Try again on the next run.
    }
    try {
      // Keep the next 3 days of reminders scheduled even if the app isn't opened.
      await Notifier.reschedule(
        await AppSettings.load(reload: true),
        await PrayerSettings.load(reload: true),
        await VerseLibrary.load(),
      );
    } catch (_) {}
    return true;
  });
}

class WallpaperService {
  static Verse currentVerse(AppSettings s, VerseLibrary lib) {
    final pin = s.pinnedRef;
    return (pin == null ? null : lib.byRef(pin) ?? s.savedVerses[pin]) ?? lib.forDay(DateTime.now());
  }

  /// Sets the wallpaper unless today's one is already set.
  /// [force] sets it even if nothing changed (the "Set as lock screen" button).
  static Future<bool> applyIfNeeded({bool force = false}) async {
    if (!isAndroidDevice) return false;
    final s = await AppSettings.load(reload: true);
    if (!force && !s.autoDaily) return false;
    L.lang = s.lang; // surah names on the wallpaper follow the app language

    final lib = await VerseLibrary.load();
    final verse = currentVerse(s, lib);
    final prefs = await SharedPreferences.getInstance();
    final stamp = '${dayKey(DateTime.now())}|${verse.ref}|${s.signature()}';
    if (!force && prefs.getString('lastApplied') == stamp) return false;

    final size = await LockWallpaper.screenSize();
    final photo = await decodePhoto(await loadPhoto(s));
    final png = await renderWallpaper(verse, s, size.width, size.height, photo: photo);
    photo?.dispose();
    final dir = await getApplicationSupportDirectory();
    final file = File('${dir.path}/wallpaper.png');
    await file.writeAsBytes(png, flush: true);
    await LockWallpaper.setWallpaper(file.path, target: s.target);
    await prefs.setString('lastApplied', stamp);
    return true;
  }

  /// The user's photo, if the photo style is chosen and the file still exists.
  static Future<Uint8List?> loadPhoto(AppSettings s) async {
    final path = s.photoPath;
    if (s.style != WallStyle.photo || path == null) return null;
    return readPhoto(path);
  }

  /// Bytes of a photo: a bundled one ("asset:assets/backgrounds/x.jpg") or the user's own file.
  static Future<Uint8List?> readPhoto(String path) async {
    try {
      if (path.startsWith('asset:')) {
        final data = await rootBundle.load(path.substring(6));
        return data.buffer.asUint8List();
      }
      return await XFile(path).readAsBytes();
    } catch (_) {
      return null;
    }
  }

  static Future<void> schedule(bool on) async {
    if (!isAndroidDevice) return;
    if (on) {
      await Workmanager().registerPeriodicTask(
        dailyTaskName,
        dailyTaskName,
        frequency: const Duration(hours: 2),
      );
    } else {
      await Workmanager().cancelByUniqueName(dailyTaskName);
    }
  }
}
