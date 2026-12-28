import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'quran.dart';

/// Bundled Quran font (see pubspec.yaml).
const qFont = 'AmiriQuran';

const qGreen = Color(0xFF0B6B52);
const qInk = Color(0xFF12201B);
const qMuted = Color(0xFF55635D);
const qFaint = Color(0xFF8A9791);
const qLine = Color(0xFFE6ECE9);
const qGold = Color(0xFFC99A3A);
const qGoldText = Color(0xFF8A6420);
const qPaper = Color(0xFFFBFAF6);
const qTint = Color(0xFFF2F8F5);
const qHeaderGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0F4A3B), Color(0xFF0B2E26)],
);

/// The eight-pointed star with a number inside, used for surah and verse numbers.
class StarBadge extends StatelessWidget {
  final int number;
  final double size;
  final Color fill;
  final Color stroke;
  final Color textColor;
  const StarBadge(
    this.number, {
    super.key,
    this.size = 38,
    this.fill = const Color(0xFFE3F0EB),
    this.stroke = qGreen,
    this.textColor = qGreen,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _StarPainter(fill, stroke),
          child: Center(
            child: Text(
              localDigits('$number'),
              style: TextStyle(
                fontSize: number > 99 ? size * 0.27 : size * 0.32,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
        ),
      );
}

class _StarPainter extends CustomPainter {
  final Color fill, stroke;
  _StarPainter(this.fill, this.stroke);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 1;
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final rr = i.isEven ? r : r * 0.82;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
        path,
        Paint()
          ..color = stroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1);
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.fill != fill || old.stroke != stroke;
}

String surahType(Surah s) => s.type == 'meccan' ? t('Meccan') : t('Medinan');

String surahSubtitle(Surah s) =>
    '${s.meaning} · ${surahType(s)} · ${t('{n} verses', {'n': localDigits('${s.verses}')})}';

/// Translation text. Footnote markers such as [1] are drawn as small raised
/// numbers when [markers] is true (the notes are shown), and left out otherwise.
TextSpan translationSpan(String text, TextStyle style, {bool markers = true}) {
  if (!markers) {
    return TextSpan(style: style, text: text.replaceAll(RegExp(r'\s*\[[0-9০-৯٠-٩۰-۹]+\]'), ''));
  }
  final size = style.fontSize ?? 16;
  final spans = <InlineSpan>[];
  var last = 0;
  for (final m in footnoteMarker.allMatches(text)) {
    if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
    spans.add(WidgetSpan(
      alignment: PlaceholderAlignment.top,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: Text(
          m[1]!,
          style: TextStyle(fontSize: size * 0.6, height: 1.0, fontWeight: FontWeight.w700, color: qGreen),
        ),
      ),
    ));
    last = m.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  return TextSpan(style: style, children: spans);
}

/// Footnotes as published. The only markup in the sources is <b>…</b>, drawn as bold.
TextSpan notesSpan(String notes, TextStyle style) {
  final spans = <TextSpan>[];
  var bold = false;
  for (final part in notes.split(RegExp(r'(?=<b>)|(?=</b>)'))) {
    var p = part;
    if (p.startsWith('<b>')) {
      bold = true;
      p = p.substring(3);
    } else if (p.startsWith('</b>')) {
      bold = false;
      p = p.substring(4);
    }
    if (p.isNotEmpty) {
      spans.add(TextSpan(text: p, style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null));
    }
  }
  return TextSpan(style: style, children: spans);
}

/// Short label for the translation switch in the reader's top bar.
const trLabel = {'en': 'EN', 'bn': 'বাং', 'hi': 'हि', 'ur': 'اردو'};

/// Reading themes: calm colours for day, evening and night reading.
class ReaderPalette {
  final String name;
  final bool dark;
  final Color bg, bar, line, card, cardBorder, tint, tintBorder, text, tr, muted, noteBg, accent, badgeText;
  const ReaderPalette({
    required this.name,
    required this.dark,
    required this.bg,
    required this.bar,
    required this.line,
    required this.card,
    required this.cardBorder,
    required this.tint,
    required this.tintBorder,
    required this.text,
    required this.tr,
    required this.muted,
    required this.noteBg,
    required this.accent,
    required this.badgeText,
  });
}

const readerPalettes = <String, ReaderPalette>{
  'light': ReaderPalette(
    name: 'Light',
    dark: false,
    bg: qPaper,
    bar: Colors.white,
    line: qLine,
    card: Colors.white,
    cardBorder: Color(0xFFECEFEC),
    tint: qTint,
    tintBorder: Color(0xFFB9DCCD),
    text: qInk,
    tr: Color(0xFF2E3B35),
    muted: qMuted,
    noteBg: Color(0xFFF4F6F5),
    accent: qGreen,
    badgeText: qGoldText,
  ),
  'sepia': ReaderPalette(
    name: 'Sepia',
    dark: false,
    bg: Color(0xFFF3EAD6),
    bar: Color(0xFFF8F1E1),
    line: Color(0xFFE4D6B8),
    card: Color(0xFFFBF5E7),
    cardBorder: Color(0xFFE6D9BD),
    tint: Color(0xFFF0E4C6),
    tintBorder: Color(0xFFD6BD86),
    text: Color(0xFF3A2E1F),
    tr: Color(0xFF4A3D2B),
    muted: Color(0xFF7A6A51),
    noteBg: Color(0xFFEFE3C9),
    accent: Color(0xFF7A5A1E),
    badgeText: Color(0xFF7A5A1E),
  ),
  'night': ReaderPalette(
    name: 'Night',
    dark: true,
    bg: Color(0xFF0E1513),
    bar: Color(0xFF131C19),
    line: Color(0xFF22302B),
    card: Color(0xFF16201D),
    cardBorder: Color(0xFF22302B),
    tint: Color(0xFF1A2B25),
    tintBorder: Color(0xFF2F5A4C),
    text: Color(0xFFE9E4D6),
    tr: Color(0xFFC6CDC8),
    muted: Color(0xFF8E9A94),
    noteBg: Color(0xFF1B2622),
    accent: Color(0xFF7FC4A8),
    badgeText: Color(0xFFE9CF8F),
  ),
};
