import 'package:flutter/material.dart';

/// A painting of a well-known mosque, one for each prayer.
enum Scene {
  // file, colour of the veil behind white text, and how far down the painting
  // the small header begins (as a share of the picture's width)
  fajr('fajr', Color(0xFF241E44), 0.17), // Masjid an-Nabawi
  dhuhr('dhuhr', Color(0xFF12324C), 0.38), // Sixty Dome Mosque, Bagerhat
  asr('asr', Color(0xFF0C2C36), 0.25), // Dome of the Rock
  maghrib('maghrib', Color(0xFF1E1230), 0.24), // Hagia Sophia
  isha('isha', Color(0xFF060C24), 0.22), // Tara Masjid, Dhaka
  morning('morning', Color(0xFF1C3A52), 0.17); // Bibi-Khanym, Samarkand

  final String file;
  final Color veil;
  final double top;
  const Scene(this.file, this.veil, this.top);

  String get asset => 'assets/scenes/$file.webp';

  /// The painting for a prayer name such as "Maghrib".
  static Scene forPrayer(String name) => switch (name) {
        'Fajr' => fajr,
        'Dhuhr' => dhuhr,
        'Asr' => asr,
        'Maghrib' => maghrib,
        _ => isha,
      };

  /// Used when there is no location yet, so no prayer times: by the clock.
  static Scene forHour(int hour) => switch (hour) {
        < 5 => isha,
        < 7 => fajr,
        < 11 => morning,
        < 15 => dhuhr,
        < 17 => asr,
        < 19 => maghrib,
        _ => isha,
      };
}

/// The top of a page: a painting with a dark veil, so white text stays readable.
class SceneHeader extends StatelessWidget {
  final Scene scene;
  final double height;
  final Widget child;
  final double? top; // another starting point in the painting than [Scene.top]
  const SceneHeader({super.key, required this.scene, required this.height, required this.child, this.top});

  @override
  Widget build(BuildContext context) {
    final v = scene.veil;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, box) {
            // All paintings are 4 wide by 5 high.
            final spare = box.maxWidth * 1.25 - height;
            final y = spare <= 0 ? 0.0 : ((top ?? scene.top) * box.maxWidth / spare).clamp(0.0, 1.0) * 2 - 1;
            return Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: v),
                Image.asset(scene.asset, fit: BoxFit.cover, alignment: Alignment(0, y), excludeFromSemantics: true),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [v.withAlpha(165), v.withAlpha(125), v.withAlpha(0)],
                      stops: const [0, 0.42, 0.7],
                    ),
                  ),
                ),
                child,
              ],
            );
          },
        ),
      ),
    );
  }
}
