import 'package:flutter/services.dart';

/// Photos dropped into assets/backgrounds/ (see the README there).
Future<List<String>> bundledPhotos() async {
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final image = RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false);
    return manifest
        .listAssets()
        .where((a) => a.startsWith('assets/backgrounds/') && image.hasMatch(a))
        .toList()
      ..sort();
  } catch (_) {
    return [];
  }
}

/// "Name (Unsplash)" for each line of assets/backgrounds/credits.txt.
Future<List<String>> photoCredits() async {
  try {
    final text = await rootBundle.loadString('assets/backgrounds/credits.txt');
    final out = <String>{};
    for (final line in text.split('\n')) {
      final parts = line.split('|').map((e) => e.trim()).toList();
      if (parts.length >= 3 && parts[1].isNotEmpty) out.add('${parts[1]} (${parts[2]})');
    }
    return out.toList();
  } catch (_) {
    return [];
  }
}
