import 'package:ayah_lock/widgets/scene.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('each prayer has its own painting', () {
    final scenes = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'].map(Scene.forPrayer).toSet();
    expect(scenes.length, 5);
  });

  test('every painting is bundled in the app', () async {
    for (final s in Scene.values) {
      expect((await rootBundle.load(s.asset)).lengthInBytes, greaterThan(10000), reason: s.asset);
    }
  });
}
