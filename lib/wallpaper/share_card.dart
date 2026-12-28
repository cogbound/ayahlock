import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../data/verses.dart';
import 'renderer.dart' show quranFontFamily;

/// A background for shared verse images (separate from the lock screen design).
class ShareStyle {
  final String key, name; // name is English; shown through t()
  final List<ui.Color> colors; // gradient colours
  final bool radial; // glow from the top instead of a diagonal gradient
  final ui.Color ink, inkSoft, accent;
  final bool pattern; // faint star lattice and a soft glow
  final bool frame; // thin gold frame
  final bool hills; // drawn hills at the bottom
  final bool photo; // the user's own photo
  final bool free;
  const ShareStyle(this.key, this.name, this.colors, this.ink, this.inkSoft, this.accent,
      {this.radial = false,
      this.pattern = false,
      this.frame = false,
      this.hills = false,
      this.photo = false,
      this.free = false});
}

const shareStyles = <ShareStyle>[
  ShareStyle('emerald', 'Emerald', [ui.Color(0xFF12523F), ui.Color(0xFF0B2E26), ui.Color(0xFF081F1A)],
      ui.Color(0xFFF6F1E4), ui.Color(0xFFDCE4E0), ui.Color(0xFFE9CF8F),
      pattern: true, free: true),
  ShareStyle('night', 'Night', [ui.Color(0xFF1A2B25), ui.Color(0xFF0E1513)],
      ui.Color(0xFFF4E3B8), ui.Color(0xFFD7DDD9), ui.Color(0xFFC99A3A),
      radial: true, frame: true, free: true),
  ShareStyle('minimal', 'Minimal', [ui.Color(0xFFFBFAF6), ui.Color(0xFFFBFAF6)],
      ui.Color(0xFF12201B), ui.Color(0xFF2E3B35), ui.Color(0xFF0B6B52), free: true),
  ShareStyle('yours', 'Your photo', [ui.Color(0xFFE9A86B), ui.Color(0xFFC9706A), ui.Color(0xFF5B3B55)],
      ui.Color(0xFFFFFFFF), ui.Color(0xFFF3ECEA), ui.Color(0xFFFFE1B0), photo: true, free: true),
  ShareStyle('dawn', 'Dawn', [ui.Color(0xFFF6DCC8), ui.Color(0xFFF8EBDD), ui.Color(0xFFFBF5E7)],
      ui.Color(0xFF2B2216), ui.Color(0xFF5A4A33), ui.Color(0xFF0B6B52)),
  ShareStyle('hills', 'Hills', [ui.Color(0xFF8EA3B3), ui.Color(0xFFC9C0B0), ui.Color(0xFF6E7F78)],
      ui.Color(0xFFFFFFFF), ui.Color(0xFFEEF2F0), ui.Color(0xFFF4E3B8), hills: true),
  ShareStyle('twilight', 'Twilight', [ui.Color(0xFF3B2F5C), ui.Color(0xFF1E1B3A), ui.Color(0xFF120F24)],
      ui.Color(0xFFF3EEFF), ui.Color(0xFFD9D3EC), ui.Color(0xFFE9CF8F)),
  ShareStyle('ocean', 'Ocean', [ui.Color(0xFF0F4C6B), ui.Color(0xFF0A2F45), ui.Color(0xFF071E2E)],
      ui.Color(0xFFEEF8FC), ui.Color(0xFFCFE6EF), ui.Color(0xFF9FD3E6)),
  ShareStyle('desert', 'Desert', [ui.Color(0xFFC98A4B), ui.Color(0xFF8E5A2E), ui.Color(0xFF5A3518)],
      ui.Color(0xFFFFF6E6), ui.Color(0xFFF3E3CB), ui.Color(0xFFF6E2B8)),
  ShareStyle('rose', 'Rose', [ui.Color(0xFFF6DEE0), ui.Color(0xFFEBC2C9), ui.Color(0xFFDCA3AE)],
      ui.Color(0xFF3A1F25), ui.Color(0xFF5C3A41), ui.Color(0xFF8A3B4C)),
];

ShareStyle shareStyleFor(String key) =>
    shareStyles.firstWhere((s) => s.key == key, orElse: () => shareStyles.first);

/// Sizes for social media, in pixels.
const shareFormats = <String, ({int w, int h})>{
  'story': (w: 1080, h: 1920),
  'square': (w: 1080, h: 1080),
  'portrait': (w: 1080, h: 1350),
};

/// Draws a verse as a shareable image. Text comes from [verse] unchanged.
Future<ui.Image> renderShareCard({
  required Verse verse,
  required String lang,
  required ShareStyle style,
  required int width,
  required int height,
  required String appName,
  String? tagline,
  ui.Image? photo,
}) async {
  final w = width.toDouble(), h = height.toDouble();
  final s = w / 360; // the designs are drawn 360 points wide
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec, ui.Rect.fromLTWH(0, 0, w, h));

  _background(c, w, h, s, style, photo);

  final padX = 30 * s;
  final maxW = w - padX * 2;
  final tall = h / w > 1.5;
  final top = (tall ? 44 : 26) * s;
  final bottom = (tall ? 30 : 20) * s;

  // Surah and verse number in a small pill at the top.
  final label = _para(verse.label.toUpperCase(), 11 * s, style.accent, ui.TextDirection.ltr, maxW,
      letterSpacing: 1.6 * s, bold: true);
  final lw = math.min(maxW, label.longestLine + 28 * s), lh = label.height + 12 * s;
  final pill = ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH((w - lw) / 2, top, lw, lh), ui.Radius.circular(lh / 2));
  c.drawRRect(
      pill,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1 * s
        ..color = style.accent.withAlpha(115));
  c.drawParagraph(label, ui.Offset((w - label.width) / 2, top + 6 * s));

  // App name (and a short line on tall images) at the bottom.
  final name = _para(appName, 13 * s, style.ink, ui.TextDirection.ltr, maxW, bold: true, align: ui.TextAlign.left);
  final tag = tall && tagline != null
      ? _para(tagline, 10 * s, style.inkSoft.withAlpha(190), ui.TextDirection.ltr, maxW, align: ui.TextAlign.left)
      : null;
  final logo = 22 * s;
  final textW = math.max(name.longestLine, tag?.longestLine ?? 0);
  final footH = math.max(logo, name.height + (tag?.height ?? 0));
  final footY = h - bottom - footH;
  final footX = (w - (logo + 9 * s + textW)) / 2;
  _crescent(c, ui.Offset(footX + logo / 2, footY + footH / 2), logo / 2, style.accent);
  c.drawParagraph(name, ui.Offset(footX + logo + 9 * s, footY + (footH - name.height - (tag?.height ?? 0)) / 2));
  if (tag != null) {
    c.drawParagraph(tag, ui.Offset(footX + logo + 9 * s, footY + (footH - name.height - tag.height) / 2 + name.height));
  }

  // Arabic, a small divider, and the translation, shrunk until they fit.
  final areaTop = top + lh + 18 * s, areaBottom = footY - 18 * s;
  final areaH = areaBottom - areaTop;
  final translation = verse.translation(lang);
  final trDir = isRtl(lang) && verse.texts.containsKey(lang) ? ui.TextDirection.rtl : ui.TextDirection.ltr;
  var k = 1.0;
  late ui.Paragraph ar, tr;
  late double gap, total;
  while (true) {
    ar = _para(verse.arabic, (tall ? 31 : 26) * s * k, style.ink, ui.TextDirection.rtl, maxW,
        height: 2.0, fontFamily: quranFontFamily);
    tr = _para(translation, (tall ? 16 : 15) * s * k, style.inkSoft, trDir, maxW, height: lang == 'ur' ? 2.1 : 1.65);
    gap = 18 * s * k;
    total = ar.height + gap + 14 * s + gap + tr.height;
    if (total <= areaH || k < 0.4) break;
    k *= 0.92;
  }
  var y = areaTop + (areaH - total) / 2;
  c.drawParagraph(ar, ui.Offset(padX, y));
  y += ar.height + gap;
  _divider(c, w / 2, y + 7 * s, s, style.accent);
  y += 14 * s + gap;
  c.drawParagraph(tr, ui.Offset(padX, y));

  final picture = rec.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  return image;
}

Future<Uint8List> shareCardPng(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void _background(ui.Canvas c, double w, double h, double s, ShareStyle st, ui.Image? photo) {
  final rect = ui.Rect.fromLTWH(0, 0, w, h);
  if (st.photo && photo != null) {
    // Cover-fit the photo, then darken it so the text stays readable.
    final iw = photo.width.toDouble(), ih = photo.height.toDouble();
    final scale = math.max(w / iw, h / ih);
    final sw = w / scale, sh = h / scale;
    c.drawImageRect(photo, ui.Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh), rect,
        ui.Paint()..filterQuality = ui.FilterQuality.medium);
    c.drawRect(
        rect,
        ui.Paint()
          ..shader = ui.Gradient.linear(ui.Offset.zero, ui.Offset(0, h),
              [const ui.Color(0x55000000), const ui.Color(0x80000000), const ui.Color(0x99000000)], [0, 0.5, 1]));
    return;
  }
  final paint = ui.Paint();
  if (st.radial) {
    paint.shader = ui.Gradient.radial(ui.Offset(w / 2, 0), math.max(w, h) * 0.9, st.colors, const [0, 0.75]);
  } else {
    final n = st.colors.length;
    paint.shader = ui.Gradient.linear(ui.Offset(w * 0.35, 0), ui.Offset(w * 0.65, h), st.colors,
        [for (var i = 0; i < n; i++) i / (n - 1)]);
  }
  c.drawRect(rect, paint);

  if (st.pattern) {
    _stars(c, w, h, s, st.accent.withAlpha(20));
    c.drawCircle(
        ui.Offset(w / 2, h * 0.38),
        w * 0.6,
        ui.Paint()
          ..shader = ui.Gradient.radial(ui.Offset(w / 2, h * 0.38), w * 0.6,
              [st.accent.withAlpha(40), st.accent.withAlpha(0)]));
  }
  if (st.hills) {
    final back = ui.Path()..moveTo(0, h * 0.78);
    final front = ui.Path()..moveTo(0, h * 0.86);
    const b = [[0.18, 0.70], [0.30, 0.75], [0.46, 0.66], [0.62, 0.77], [0.76, 0.72], [1.0, 0.80]];
    const f = [[0.22, 0.81], [0.40, 0.86], [0.58, 0.80], [0.80, 0.86], [1.0, 0.84]];
    for (final p in b) {
      back.lineTo(w * p[0], h * p[1]);
    }
    for (final p in f) {
      front.lineTo(w * p[0], h * p[1]);
    }
    for (final p in [back, front]) {
      p
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
    }
    c.drawPath(back, ui.Paint()..color = const ui.Color(0xFF3D4F4A));
    c.drawPath(front, ui.Paint()..color = const ui.Color(0xFF2A3834));
    c.drawRect(rect, ui.Paint()..color = const ui.Color(0x55101A17));
  }
  if (st.frame) {
    final inset = 18 * s;
    c.drawRRect(
        ui.RRect.fromRectAndRadius(rect.deflate(inset), ui.Radius.circular(18 * s)),
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 1.2 * s
          ..color = st.accent.withAlpha(140));
  }
}

/// Faint lattice of eight-pointed stars.
void _stars(ui.Canvas c, double w, double h, double s, ui.Color color) {
  final paint = ui.Paint()
    ..color = color
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 1 * s;
  final step = 52 * s, r = 19 * s;
  for (var y = 0.0; y < h + step; y += step) {
    for (var x = 0.0; x < w + step; x += step) {
      final p = ui.Path();
      for (var i = 0; i < 16; i++) {
        final a = -math.pi / 2 + i * math.pi / 8;
        final rr = i.isEven ? r : r * 0.42;
        final pt = ui.Offset(x + math.cos(a) * rr, y + math.sin(a) * rr);
        i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
      }
      p.close();
      c.drawPath(p, paint);
    }
  }
}

void _divider(ui.Canvas c, double cx, double cy, double s, ui.Color color) {
  final line = ui.Paint()
    ..color = color.withAlpha(200)
    ..strokeWidth = 1 * s;
  c.drawLine(ui.Offset(cx - 60 * s, cy), ui.Offset(cx - 12 * s, cy), line);
  c.drawLine(ui.Offset(cx + 12 * s, cy), ui.Offset(cx + 60 * s, cy), line);
  final d = ui.Path()
    ..moveTo(cx, cy - 6 * s)
    ..lineTo(cx + 6 * s, cy)
    ..lineTo(cx, cy + 6 * s)
    ..lineTo(cx - 6 * s, cy)
    ..close();
  c.drawPath(
      d,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.2 * s
        ..color = color);
  c.drawCircle(ui.Offset(cx, cy), 1.6 * s, ui.Paint()..color = color);
}

void _crescent(ui.Canvas c, ui.Offset center, double r, ui.Color color) {
  final outer = ui.Path()..addOval(ui.Rect.fromCircle(center: center, radius: r));
  final inner = ui.Path()
    ..addOval(ui.Rect.fromCircle(center: center + ui.Offset(r * 0.45, -r * 0.3), radius: r * 0.82));
  c.drawPath(ui.Path.combine(ui.PathOperation.difference, outer, inner), ui.Paint()..color = color);
}

ui.Paragraph _para(
  String text,
  double size,
  ui.Color color,
  ui.TextDirection dir,
  double maxW, {
  double height = 1.3,
  double letterSpacing = 0,
  bool bold = false,
  ui.TextAlign align = ui.TextAlign.center,
  String? fontFamily,
}) {
  final b = ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: align, textDirection: dir))
    ..pushStyle(ui.TextStyle(
      color: color,
      fontSize: size,
      height: height,
      letterSpacing: letterSpacing,
      fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400,
      fontFamily: fontFamily,
    ))
    ..addText(text);
  return b.build()..layout(ui.ParagraphConstraints(width: maxW));
}
