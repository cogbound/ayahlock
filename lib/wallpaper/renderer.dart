import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../data/settings.dart';
import '../data/verses.dart';

/// How a drawn theme is decorated.
enum Deco { pattern, stars, dunes, waves, skyline, none }

/// Bundled Quran font (see pubspec.yaml), used for all Quran Arabic.
const quranFontFamily = 'AmiriQuran';

/// A built-in background drawn by the app (no image files needed).
class WallTheme {
  final String key, name; // name is English; shown through t()
  final List<ui.Color> background; // gradient, top to bottom
  final ui.Color arabic, text, label, ornament;
  final Deco deco;
  const WallTheme(this.key, this.name, this.background, this.arabic, this.text, this.label, this.ornament, this.deco);
}

const _gold = ui.Color(0xFFE9CF8F);
const _cream = ui.Color(0xFFF4E3B8);
const _warm = ui.Color(0xFFFFE7B8);

const wallThemes = <WallTheme>[
  WallTheme('emerald', 'Emerald', [ui.Color(0xFF11533F), ui.Color(0xFF0B2E26), ui.Color(0xFF071A16)],
      _cream, ui.Color(0xFFF6F1E4), _gold, ui.Color(0xFFC99A3A), Deco.pattern),
  WallTheme('night', 'Night sky', [ui.Color(0xFF1A2A5A), ui.Color(0xFF0D1636), ui.Color(0xFF050914)],
      _cream, ui.Color(0xFFF2F4FA), _gold, _gold, Deco.stars),
  WallTheme('twilight', 'Twilight', [ui.Color(0xFF5B3B8C), ui.Color(0xFF32235E), ui.Color(0xFF120D26)],
      ui.Color(0xFFF7E6C4), ui.Color(0xFFF7F2FF), ui.Color(0xFFF0D49A), ui.Color(0xFFF0D49A), Deco.stars),
  WallTheme('desert', 'Desert', [ui.Color(0xFFE2A86B), ui.Color(0xFFB86B3E), ui.Color(0xFF5A2E1F)],
      ui.Color(0xFFFFF4DE), ui.Color(0xFFFFFFFF), _warm, _warm, Deco.dunes),
  WallTheme('ocean', 'Ocean', [ui.Color(0xFF1B6F8A), ui.Color(0xFF0E4458), ui.Color(0xFF062030)],
      _cream, ui.Color(0xFFF2FAFC), ui.Color(0xFFBDE6EE), ui.Color(0xFFBDE6EE), Deco.waves),
  WallTheme('rose', 'Rose', [ui.Color(0xFF8A4560), ui.Color(0xFF4E2638), ui.Color(0xFF1E0E16)],
      ui.Color(0xFFFBE3D0), ui.Color(0xFFFFF5F7), ui.Color(0xFFF3C9A8), ui.Color(0xFFF3C9A8), Deco.skyline),
  WallTheme('dawn', 'Golden dawn', [ui.Color(0xFFD9A15A), ui.Color(0xFF8C5A2B), ui.Color(0xFF2E1D0E)],
      ui.Color(0xFFFFF4DE), ui.Color(0xFFFFFFFF), _warm, _warm, Deco.skyline),
  WallTheme('forest', 'Forest', [ui.Color(0xFF55632E), ui.Color(0xFF323D1A), ui.Color(0xFF13180A)],
      _cream, ui.Color(0xFFF2F1E4), _gold, ui.Color(0xFFC99A3A), Deco.pattern),
  WallTheme('minimal', 'Minimal', [ui.Color(0xFF121614), ui.Color(0xFF121614), ui.Color(0xFF121614)],
      ui.Color(0xFFFFFFFF), ui.Color(0xFFE6E9E7), ui.Color(0xFF8F9A95), ui.Color(0xFF4B5551), Deco.none),
];

WallTheme themeFor(String key) => wallThemes.firstWhere((t) => t.key == key, orElse: () => wallThemes.first);

/// The theme a setting shows (older settings used the "minimal" style directly).
WallTheme themeOf(AppSettings s) => s.style == WallStyle.minimal ? themeFor('minimal') : themeFor(s.themeKey);

class _Palette {
  final List<ui.Color> background;
  final ui.Color arabic, text, label, ornament;
  final bool pattern, shadow;
  const _Palette(this.background, this.arabic, this.text, this.label, this.ornament, this.pattern,
      {this.shadow = false});

  factory _Palette.of(WallTheme t) => _Palette(t.background, t.arabic, t.text, t.label, t.ornament,
      t.deco == Deco.pattern, shadow: t.deco != Deco.none);
}

const _photoPalette = _Palette(
  [ui.Color(0xFF0B2E26), ui.Color(0xFF0B2E26), ui.Color(0xFF0B2E26)],
  ui.Color(0xFFF4E3B8),
  ui.Color(0xFFFFFFFF),
  ui.Color(0xFFF4E3B8),
  ui.Color(0xFFF4E3B8),
  false,
  shadow: true,
);

/// Decodes the user's photo. [targetWidth] makes a smaller copy for quick previews.
/// The caller disposes the result.
Future<ui.Image?> decodePhoto(Uint8List? bytes, {int? targetWidth}) async {
  if (bytes == null) return null;
  try {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: targetWidth);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  } catch (_) {
    return null;
  }
}

/// Draws the wallpaper as a PNG. Works in the app and in the background task.
Future<Uint8List> renderWallpaper(Verse verse, AppSettings s, int width, int height,
    {ui.Image? photo, String? footer}) async {
  final image = await renderWallpaperImage(verse, s, width, height, photo: photo, footer: footer);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// Draws the wallpaper as an image (used directly for fast previews).
/// [footer] adds a small line at the bottom (the app name on shared images).
Future<ui.Image> renderWallpaperImage(Verse verse, AppSettings s, int width, int height,
    {ui.Image? photo, String? footer}) async {
  final w = width.toDouble(), h = height.toDouble();
  final usePhoto = s.style == WallStyle.photo && photo != null;
  final theme = themeOf(s);
  final pal = usePhoto ? _photoPalette : _Palette.of(theme);
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, w, h));
  final full = ui.Rect.fromLTWH(0, 0, w, h);

  // Background
  if (usePhoto) {
    _drawCover(canvas, photo!, full);
    canvas.drawRect(
      full,
      ui.Paint()..color = ui.Color.fromARGB((s.overlay.clamp(0.0, 0.9) * 255).round(), 8, 16, 14),
    );
  } else {
    canvas.drawRect(
      full,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          ui.Offset.zero,
          ui.Offset(w * 0.35, h),
          pal.background,
          const [0.0, 0.55, 1.0],
        ),
    );
    switch (theme.deco) {
      case Deco.pattern:
        _drawPattern(canvas, w, h, pal.label);
      case Deco.stars:
        _drawStars(canvas, w, h, pal.label);
      case Deco.dunes:
        _drawDunes(canvas, w, h, theme.background.last);
      case Deco.waves:
        _drawWaves(canvas, w, h, pal.label);
      case Deco.skyline:
        _drawSkyline(canvas, w, h, theme.background.last);
      case Deco.none:
        break;
    }
  }

  // Verse block: shrink until it fits in half the screen.
  final margin = w * 0.09;
  final maxW = w - margin * 2;
  final textAlign = switch (s.align) {
    'left' => ui.TextAlign.left,
    'right' => ui.TextAlign.right,
    _ => ui.TextAlign.center,
  };
  // 1. Find the normal size that fits this verse in half the screen.
  var fit = 1.0;
  late _Block block;
  for (var i = 0; i < 16; i++) {
    block = _layout(verse, s, pal, w, maxW, fit, textAlign);
    if (block.height <= h * 0.5) break;
    fit *= 0.9;
  }
  // 2. Apply the user's text size on top, allowing up to 80% of the screen.
  var scale = fit * s.textScale.clamp(0.6, 1.6);
  for (var i = 0; i < 16; i++) {
    block = _layout(verse, s, pal, w, maxW, scale, textAlign);
    if (block.height <= h * 0.8) break;
    scale *= 0.92;
  }

  // Place the block's centre at textPos, kept fully on screen.
  final lowest = math.max(h * 0.05, h * 0.96 - block.height);
  var y = math.min(math.max(s.textPos * h - block.height / 2, h * 0.05), lowest);

  // Ornaments follow the alignment.
  double anchor(double halfWidth) => switch (s.align) {
        'left' => margin + halfWidth,
        'right' => w - margin - halfWidth,
        _ => w / 2,
      };
  final ornamentPaint = ui.Paint()
    ..color = pal.ornament
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = w * 0.0025;

  if (pal.pattern) {
    final r = block.ornament / 2;
    _star(canvas, ui.Offset(anchor(r), y + r), r, ornamentPaint);
  }
  y += block.ornament + block.gap;

  final ar = block.arabic;
  if (ar != null) {
    canvas.drawParagraph(ar, ui.Offset(margin, y));
    y += ar.height + block.gap;
    final half = w * (pal.pattern ? 0.09 : 0.04);
    final x = anchor(half);
    canvas.drawLine(ui.Offset(x - half, y), ui.Offset(x + half, y), ornamentPaint);
    y += block.gap;
  }
  canvas.drawParagraph(block.translation, ui.Offset(margin, y));
  y += block.translation.height + block.gap;
  canvas.drawParagraph(block.label, ui.Offset(margin, y));

  if (footer != null) {
    final f = _para(footer, w * 0.03, pal.label.withAlpha(210), ui.TextDirection.ltr, maxW, ui.TextAlign.center,
        letterSpacing: w * 0.003);
    canvas.drawParagraph(f, ui.Offset(margin, h - f.height - h * 0.035));
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  return image;
}

/// Fills [dst] with the photo, cropping the edges like "cover".
void _drawCover(ui.Canvas c, ui.Image img, ui.Rect dst) {
  final iw = img.width.toDouble(), ih = img.height.toDouble();
  final scale = math.max(dst.width / iw, dst.height / ih);
  final sw = dst.width / scale, sh = dst.height / scale;
  final src = ui.Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh);
  c.drawImageRect(img, src, dst, ui.Paint()..filterQuality = ui.FilterQuality.medium);
}

class _Block {
  final ui.Paragraph? arabic;
  final ui.Paragraph translation, label;
  final double gap, ornament;
  _Block(this.arabic, this.translation, this.label, this.gap, this.ornament);

  double get height {
    final ar = arabic;
    return ornament + gap + (ar == null ? 0 : ar.height + gap * 2) + translation.height + gap + label.height;
  }
}

_Block _layout(Verse v, AppSettings s, _Palette pal, double w, double maxW, double scale,
    ui.TextAlign align) {
  final shadows = pal.shadow
      ? [ui.Shadow(color: const ui.Color(0x99000000), blurRadius: w * 0.008, offset: ui.Offset(0, w * 0.002))]
      : null;
  final arabic = s.showArabic
      ? _para(v.arabic, w * 0.074 * scale, pal.arabic, ui.TextDirection.rtl, maxW, align,
          lineHeight: 1.8, shadows: shadows, fontFamily: quranFontFamily)
      : null;
  final translation = _para(
    v.translation(s.lang),
    w * 0.047 * scale,
    pal.text,
    isRtl(s.lang) ? ui.TextDirection.rtl : ui.TextDirection.ltr,
    maxW,
    align,
    lineHeight: s.lang == 'en' ? 1.5 : 1.7,
    shadows: shadows,
  );
  final label = _para(
    v.label.toUpperCase(),
    w * 0.03,
    pal.label,
    ui.TextDirection.ltr,
    maxW,
    align,
    letterSpacing: w * 0.004,
    shadows: shadows,
  );
  return _Block(arabic, translation, label, w * 0.04 * scale, pal.pattern ? w * 0.09 : 0);
}

ui.Paragraph _para(
  String text,
  double size,
  ui.Color color,
  ui.TextDirection dir,
  double maxW,
  ui.TextAlign align, {
  double lineHeight = 1.4,
  double letterSpacing = 0,
  List<ui.Shadow>? shadows,
  String? fontFamily,
}) {
  final b = ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: align, textDirection: dir))
    ..pushStyle(ui.TextStyle(
      color: color,
      fontSize: size,
      height: lineHeight,
      letterSpacing: letterSpacing,
      shadows: shadows,
      fontFamily: fontFamily,
    ))
    ..addText(text);
  return b.build()..layout(ui.ParagraphConstraints(width: maxW));
}

/// Faint lattice of eight-pointed stars.
void _drawPattern(ui.Canvas c, double w, double h, ui.Color color) {
  final paint = ui.Paint()
    ..color = color.withAlpha(24)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = w * 0.0018;
  final step = w / 7;
  for (var y = step / 2; y < h + step; y += step) {
    for (var x = step / 2; x < w + step; x += step) {
      _star(c, ui.Offset(x, y), step * 0.36, paint);
    }
  }
}

void _star(ui.Canvas c, ui.Offset center, double r, ui.Paint paint) {
  final path = ui.Path();
  for (var i = 0; i < 16; i++) {
    final radius = i.isEven ? r : r * 0.42;
    final a = -math.pi / 2 + i * math.pi / 8;
    final p = ui.Offset(center.dx + radius * math.cos(a), center.dy + radius * math.sin(a));
    if (i == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  path.close();
  c.drawPath(path, paint);
}

/// Scattered stars and a crescent moon. Seeded, so every day looks the same.
void _drawStars(ui.Canvas c, double w, double h, ui.Color color) {
  final rnd = math.Random(7);
  final p = ui.Paint();
  for (var i = 0; i < 140; i++) {
    final x = rnd.nextDouble() * w, y = rnd.nextDouble() * h * 0.8;
    p.color = color.withAlpha(60 + rnd.nextInt(150));
    c.drawCircle(ui.Offset(x, y), w * (0.0008 + rnd.nextDouble() * 0.0018), p);
  }
  final cx = w * 0.8, cy = h * 0.3, r = w * 0.055;
  final moon = ui.Path.combine(
    ui.PathOperation.difference,
    ui.Path()..addOval(ui.Rect.fromCircle(center: ui.Offset(cx, cy), radius: r)),
    ui.Path()..addOval(ui.Rect.fromCircle(center: ui.Offset(cx + r * 0.45, cy - r * 0.15), radius: r * 0.9)),
  );
  c.drawPath(moon, ui.Paint()..color = color.withAlpha(230));
}

/// Three layers of sand dunes along the bottom.
void _drawDunes(ui.Canvas c, double w, double h, ui.Color base) {
  const layers = [(0.70, 0.25), (0.79, 0.45), (0.88, 0.65)];
  for (final (top, dark) in layers) {
    final y = h * top;
    final path = ui.Path()
      ..moveTo(0, y + h * 0.03)
      ..cubicTo(w * 0.3, y - h * 0.04, w * 0.6, y + h * 0.06, w, y - h * 0.01)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    c.drawPath(path, ui.Paint()..color = ui.Color.lerp(base, const ui.Color(0xFF000000), dark)!);
  }
}

/// Soft wave lines across the lower half.
void _drawWaves(ui.Canvas c, double w, double h, ui.Color color) {
  final p = ui.Paint()
    ..color = color.withAlpha(45)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = w * 0.003;
  for (var i = 0; i < 7; i++) {
    final y0 = h * (0.58 + i * 0.06);
    final path = ui.Path()..moveTo(0, y0);
    for (var x = 0.0; x <= w; x += w / 48) {
      path.lineTo(x, y0 + math.sin(x / w * math.pi * 3 + i) * h * 0.012);
    }
    c.drawPath(path, p);
  }
}

/// A mosque silhouette: a dome, two side domes and two minarets.
void _drawSkyline(ui.Canvas c, double w, double h, ui.Color base) {
  final p = ui.Paint()..color = ui.Color.lerp(base, const ui.Color(0xFF000000), 0.55)!;
  final ground = h * 0.92;
  c.drawRect(ui.Rect.fromLTRB(0, ground, w, h), p);
  // Main dome with a finial
  final cx = w / 2, domeR = w * 0.15, wall = h * 0.05;
  c.drawRect(ui.Rect.fromLTRB(cx - domeR, ground - wall, cx + domeR, ground), p);
  c.drawOval(ui.Rect.fromCircle(center: ui.Offset(cx, ground - wall), radius: domeR), p);
  c.drawRect(ui.Rect.fromCenter(center: ui.Offset(cx, ground - wall - domeR - w * 0.025), width: w * 0.008, height: w * 0.06), p);
  // Side domes
  for (final sx in [w * 0.32, w * 0.68]) {
    c.drawRect(ui.Rect.fromLTRB(sx - w * 0.07, ground - h * 0.03, sx + w * 0.07, ground), p);
    c.drawOval(ui.Rect.fromCircle(center: ui.Offset(sx, ground - h * 0.03), radius: w * 0.07), p);
  }
  // Minarets
  for (final mx in [w * 0.12, w * 0.88]) {
    final top = ground - h * 0.22;
    c.drawRect(ui.Rect.fromLTRB(mx - w * 0.022, top, mx + w * 0.022, ground), p);
    c.drawRect(ui.Rect.fromLTRB(mx - w * 0.034, top + h * 0.05, mx + w * 0.034, top + h * 0.06), p);
    c.drawOval(ui.Rect.fromCircle(center: ui.Offset(mx, top), radius: w * 0.026), p);
    c.drawRect(ui.Rect.fromCenter(center: ui.Offset(mx, top - w * 0.04), width: w * 0.006, height: w * 0.04), p);
  }
}
