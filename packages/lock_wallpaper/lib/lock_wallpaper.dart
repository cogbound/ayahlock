import 'package:flutter/services.dart';

class ScreenSize {
  final int width, height;
  const ScreenSize(this.width, this.height);
}

class LockWallpaper {
  static const _channel = MethodChannel('lock_wallpaper');

  /// Full screen size in pixels.
  static Future<ScreenSize> screenSize() async {
    final m = await _channel.invokeMapMethod<String, dynamic>('screenSize');
    return ScreenSize((m?['width'] as int?) ?? 1080, (m?['height'] as int?) ?? 2340);
  }

  /// Area and town name for a location, like "Mirpur, Dhaka", or null.
  static Future<String?> placeName(double lat, double lng) =>
      _channel.invokeMethod<String>('placeName', {'lat': lat, 'lng': lng});

  /// [target] is 'lock', 'home' or 'both'.
  static Future<void> setWallpaper(String path, {String target = 'lock'}) =>
      _channel.invokeMethod('setWallpaper', {'path': path, 'target': target});

  /// Saves a PNG to the phone's gallery (Pictures/Ayahlock). Returns false on
  /// Android 9 and older, where this needs a storage permission we don't ask for.
  static Future<bool> saveImage(String path, String name) async =>
      (await _channel.invokeMethod<bool>('saveImage', {'path': path, 'name': name})) ?? false;
}
