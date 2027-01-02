import 'dart:async';
import 'dart:math' as math;

import 'package:adhan/adhan.dart' show Coordinates, Qibla;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../app_state.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets/page_parts.dart';
import 'prayer_screen.dart' show placeLabel;

/// Qibla compass. Uses the magnetometer and accelerometer, so it works
/// even when the phone is tilted a little.
class QiblaScreen extends StatefulWidget {
  final AppState state;
  const QiblaScreen({super.key, required this.state});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  StreamSubscription<AccelerometerEvent>? _accSub;
  StreamSubscription<MagnetometerEvent>? _magSub;
  List<double>? _g, _m; // smoothed gravity and magnetic field
  double? _heading; // degrees from magnetic north, clockwise
  double _turns = 0; // continuous rotation for smooth animation
  bool _noSensor = false;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    _accSub = accelerometerEventStream(samplingPeriod: SensorInterval.normalInterval).listen(
      (e) => _g = _smooth(_g, [e.x, e.y, e.z]),
      onError: (_) => setState(() => _noSensor = true),
      cancelOnError: true,
    );
    _magSub = magnetometerEventStream(samplingPeriod: SensorInterval.normalInterval).listen(
      (e) {
        _m = _smooth(_m, [e.x, e.y, e.z]);
        _update();
      },
      onError: (_) => setState(() => _noSensor = true),
      cancelOnError: true,
    );
  }

  @override
  void dispose() {
    _accSub?.cancel();
    _magSub?.cancel();
    super.dispose();
  }

  List<double> _smooth(List<double>? old, List<double> v) {
    if (old == null) return v;
    const a = 0.2;
    return [for (var i = 0; i < 3; i++) old[i] + a * (v[i] - old[i])];
  }

  /// Tilt-compensated heading (the same maths as Android's getRotationMatrix + getOrientation).
  void _update() {
    final g = _g, m = _m;
    if (g == null || m == null) return;
    final ax = g[0], ay = g[1], az = g[2];
    final ex = m[0], ey = m[1], ez = m[2];
    var hx = ey * az - ez * ay, hy = ez * ax - ex * az, hz = ex * ay - ey * ax;
    final hn = math.sqrt(hx * hx + hy * hy + hz * hz);
    final an = math.sqrt(ax * ax + ay * ay + az * az);
    if (hn < 0.1 || an < 0.1) return; // in free fall or near a strong magnet
    hx /= hn;
    hy /= hn;
    hz /= hn;
    final nx = ax / an, ny = ay / an, nz = az / an;
    final my = nz * hx - nx * hz;
    final heading = (math.atan2(hy, my) * 180 / math.pi + 360) % 360;

    // Rotate the shortest way so the dial never spins all the way round.
    final prev = _heading;
    if (prev != null) {
      var diff = heading - prev;
      if (diff > 180) diff -= 360;
      if (diff < -180) diff += 360;
      _turns += diff / 360;
    } else {
      _turns = heading / 360;
    }
    setState(() => _heading = heading);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.state.prayer;

    if (!p.hasLocation) {
      return Scaffold(
        appBar: greenBar(t('Qibla')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(t('Set your location on the Prayer tab first.'), textAlign: TextAlign.center),
          ),
        ),
      );
    }

    final qibla = Qibla(Coordinates(p.lat!, p.lng!)).direction; // degrees from true north
    final heading = _heading;
    final aligned = heading != null && qiblaTurn(qibla, heading).abs() <= 3;
    if (aligned && !_wasAligned) HapticFeedback.mediumImpact();
    _wasAligned = aligned;
    return QiblaView(place: placeLabel(p.place), qibla: qibla, heading: heading, turns: _turns, noSensor: _noSensor);
  }
}

/// How far to turn: -180 to 180 degrees, positive to the right.
double qiblaTurn(double qibla, double heading) => (qibla - heading + 540) % 360 - 180;

/// What the compass page shows. Kept apart from the sensors, so it can be
/// looked at without a phone.
class QiblaView extends StatelessWidget {
  final String place;
  final double qibla; // degrees from north
  final double? heading; // null until the sensor answers
  final double turns; // heading as unbroken turns, so the dial never spins back
  final bool noSensor;
  const QiblaView({
    super.key,
    required this.place,
    required this.qibla,
    required this.heading,
    required this.turns,
    this.noSensor = false,
  });

  @override
  Widget build(BuildContext context) {
    final h = heading;
    final turn = h == null ? null : qiblaTurn(qibla, h);
    final aligned = turn != null && turn.abs() <= 3;
    final degrees = localDigits((turn ?? 0).abs().toStringAsFixed(0));

    final String title, hint;
    if (noSensor) {
      title = t('Qibla is {deg}° from North', {'deg': localDigits(qibla.toStringAsFixed(0))});
      hint = t('This phone has no compass sensor. Use the angle above with a compass.');
    } else if (turn == null) {
      title = t('Reading the compass…');
      hint = t('Hold your phone flat');
    } else if (aligned) {
      title = t('You are facing the Qibla');
      hint = t('You can pray in this direction');
    } else {
      title = turn > 0 ? t('Turn right {deg}°', {'deg': degrees}) : t('Turn left {deg}°', {'deg': degrees});
      hint = t('Hold your phone flat');
    }

    return Scaffold(
      appBar: greenBar(t('Qibla')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.location_on_outlined, size: 19, color: C.green),
              const SizedBox(width: 4),
              Flexible(
                child: Text(place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: AspectRatio(
                aspectRatio: 1,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: turns),
                  duration: const Duration(milliseconds: 250),
                  builder: (context, v, _) => CustomPaint(
                    painter: _Dial(qibla: qibla, north: -v * 360, aligned: aligned, live: h != null),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              color: aligned ? C.green : Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: cardShadow,
            ),
            child: Column(
              children: [
                // Always one line, so the card does not jump while turning.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(title,
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: 26,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: aligned ? Colors.white : C.green)),
                ),
                const SizedBox(height: 2),
                Text(hint,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, height: 1.4, color: aligned ? Colors.white : C.muted)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            t('If the direction looks wrong, move away from metal and magnets, and move the phone in a figure 8 a few times.'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: C.muted, fontSize: 15, height: 1.45),
          ),
        ],
      ),
    );
  }
}

/// The compass: a ring, the four directions, and an arrow to the Qibla. The
/// gold arc on the ring is how far there is still to turn.
class _Dial extends CustomPainter {
  final double qibla, north; // degrees; [north] is where north is drawn, clockwise from the top
  final bool aligned, live;
  _Dial({required this.qibla, required this.north, required this.aligned, required this.live});

  static Offset _at(double degrees, double r) {
    final a = (degrees - 90) * math.pi / 180;
    return Offset(math.cos(a), math.sin(a)) * r;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final k = size.shortestSide / 340; // everything is drawn for a width of 340
    final ring = 142 * k, face = 130 * k, band = 18 * k;
    final to = north + qibla; // where the Qibla is drawn

    // Ring and face
    canvas.drawCircle(
        c + Offset(0, 8 * k),
        ring,
        Paint()
          ..color = const Color(0x260C4A3C)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * k));
    canvas.drawCircle(c, ring + band / 2, Paint()..color = aligned ? C.green : const Color(0xFFD3E8E0));
    canvas.drawCircle(c, face, Paint()..color = Colors.white);

    // A faint eight-pointed star, the same as on the verse numbers
    final star = Path();
    for (var i = 0; i < 16; i++) {
      final p = c + _at(north + i * 22.5, (i.isEven ? 76 : 62) * k);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(star..close(), Paint()..color = const Color(0xFFEFF6F3));

    // Small marks, without the four places where the names stand
    for (var d = 0; d < 360; d += 6) {
      if (d % 90 == 0) continue;
      final big = d % 30 == 0;
      canvas.drawLine(
          c + _at(north + d, face - 6 * k),
          c + _at(north + d, face - (big ? 16 : 11) * k),
          Paint()
            ..color = big ? const Color(0xFF7FA99A) : const Color(0xFFC9D9D3)
            ..strokeWidth = (big ? 2 : 1.4) * k
            ..strokeCap = StrokeCap.round);
    }

    // The names stay upright while the dial turns
    const names = ['N', 'E', 'S', 'W'];
    for (var i = 0; i < 4; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: t(names[i]),
          style: TextStyle(
            fontFamily: appFont,
            fontSize: 15.5 * k,
            height: 1.2,
            fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500,
            color: i == 0 ? C.rose : C.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // Wide names move further in at the sides, so they never touch the marks.
      final d = _at(north + i * 90, 1);
      final inset = d.dx.abs() * tp.width / 2 + d.dy.abs() * tp.height / 2;
      tp.paint(canvas, c + d * (face - 19 * k - inset) - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }

    // How far there is still to turn
    final turn = (to + 540) % 360 - 180;
    if (live && !aligned) {
      canvas.drawArc(
          Rect.fromCircle(center: c, radius: ring - 3 * k),
          -math.pi / 2,
          turn * math.pi / 180,
          false,
          Paint()
            ..color = C.gold
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7 * k
            ..strokeCap = StrokeCap.round);
    }

    // The arrow: one half lighter than the other, like a folded sheet
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(to * math.pi / 180);
    final arrow = Path()
      ..moveTo(0, -56 * k) // short enough to stay clear of the names
      ..lineTo(31 * k, 42 * k)
      ..lineTo(0, 24 * k)
      ..lineTo(-31 * k, 42 * k)
      ..close();
    canvas.drawPath(
        arrow.shift(Offset.fromDirection(math.pi / 2 - to * math.pi / 180, 5 * k)),
        Paint()
          ..color = const Color(0x330C4A3C)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * k));
    for (final (left, color) in [(true, const Color(0xFF2C9A7C)), (false, C.green)]) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(left ? -60 * k : 0, -90 * k, left ? 0 : 60 * k, 60 * k));
      canvas.drawPath(arrow, Paint()..color = color);
      canvas.drawPath(
          arrow,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 8 * k);
      canvas.restore();
    }
    canvas.restore();

    // The bead on the ring marks the Qibla; it belongs under the pointer above
    final bead = c + _at(to, ring - 3 * k);
    canvas.drawCircle(bead, 14 * k, Paint()..color = Colors.white);
    canvas.drawCircle(bead, 9.5 * k, Paint()..color = aligned ? C.green : const Color(0xFFC99A3A));

    // The top of the phone
    final top = c - Offset(0, ring + band / 2 + 4 * k);
    final pointer = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(top.dx - 9 * k, top.dy - 11 * k)
      ..lineTo(top.dx + 9 * k, top.dy - 11 * k)
      ..close();
    canvas.drawPath(pointer, Paint()..color = C.deep);
  }

  @override
  bool shouldRepaint(_Dial old) =>
      old.qibla != qibla || old.north != north || old.aligned != aligned || old.live != live;
}
