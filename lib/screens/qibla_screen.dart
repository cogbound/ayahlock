import 'dart:async';
import 'dart:math' as math;

import 'package:adhan/adhan.dart' show Coordinates, Qibla;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../app_state.dart';
import '../l10n/l10n.dart';
import 'prayer_screen.dart' show placeLabel;

const _green = Color(0xFF0B6B52);
const _muted = Color(0xFF55635D);
const _gold = Color(0xFFC99A3A);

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
    final theme = Theme.of(context);

    if (!p.hasLocation) {
      return Scaffold(
        appBar: AppBar(title: Text(t('Qibla'))),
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
    var delta = heading == null ? 0.0 : (qibla - heading + 540) % 360 - 180; // -180..180
    final aligned = heading != null && delta.abs() <= 3;
    if (aligned && !_wasAligned) HapticFeedback.mediumImpact();
    _wasAligned = aligned;

    return Scaffold(
      appBar: AppBar(title: Text(t('Qibla'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(placeLabel(p.place), textAlign: TextAlign.center, style: const TextStyle(color: _muted)),
          const SizedBox(height: 4),
          Text(t('Qibla is {deg}° from North', {'deg': localDigits(qibla.toStringAsFixed(0))}),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 24),

          // Compass
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedRotation(
                  turns: -_turns,
                  duration: const Duration(milliseconds: 250),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _Dial(qibla: qibla, aligned: aligned),
                  ),
                ),
                // Fixed pointer: the top of the phone
                Positioned(
                  top: 0,
                  child: Icon(Icons.arrow_drop_down, size: 48, color: aligned ? _green : Colors.black87),
                ),
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: aligned ? _green : Colors.white,
                    boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8)],
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.mosque, size: 44, color: aligned ? Colors.white : _gold),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          if (_noSensor)
            Text(t('This phone has no compass sensor. Use the angle above with a compass.'),
                textAlign: TextAlign.center, style: const TextStyle(color: _muted))
          else if (heading == null)
            Text(t('Reading the compass…'), textAlign: TextAlign.center, style: const TextStyle(color: _muted))
          else
            Text(
              aligned
                  ? t('You are facing the Qibla')
                  : (delta > 0
                      ? t('Turn right {deg}°', {'deg': localDigits(delta.abs().toStringAsFixed(0))})
                      : t('Turn left {deg}°', {'deg': localDigits(delta.abs().toStringAsFixed(0))})),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: aligned ? _green : Colors.black87,
              ),
            ),
          const SizedBox(height: 20),
          Card(
            color: const Color(0xFFF4F6F5),
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                t('Hold your phone flat, away from metal and magnets. If the direction looks wrong, move the phone in a figure 8 a few times.'),
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compass dial: N/E/S/W, tick marks and the Kaaba marker at the Qibla angle.
class _Dial extends CustomPainter {
  final double qibla;
  final bool aligned;
  _Dial({required this.qibla, required this.aligned});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 24;

    canvas.drawCircle(c, r, Paint()..color = Colors.white);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = aligned ? _green : const Color(0xFFDCE3DF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);

    // Tick marks every 10°, longer every 30°
    final tick = Paint()
      ..color = const Color(0xFFB7C2BD)
      ..strokeWidth = 1.5;
    for (var d = 0; d < 360; d += 10) {
      final a = (d - 90) * math.pi / 180;
      final len = d % 30 == 0 ? 14.0 : 7.0;
      canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * (r - len), c + Offset(math.cos(a), math.sin(a)) * (r - 2), tick);
    }

    // N E S W
    const labels = {'N': 0, 'E': 90, 'S': 180, 'W': 270};
    labels.forEach((text, d) {
      final a = (d - 90) * math.pi / 180;
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: text == 'N' ? const Color(0xFFC0392B) : Colors.black87,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pos = c + Offset(math.cos(a), math.sin(a)) * (r - 34);
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    });

    // Line and Kaaba marker towards the Qibla
    final qa = (qibla - 90) * math.pi / 180;
    final dir = Offset(math.cos(qa), math.sin(qa));
    canvas.drawLine(
        c + dir * 50,
        c + dir * (r - 30),
        Paint()
          ..color = _gold
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round);
    final kaaba = c + dir * (r - 12);
    canvas.drawRect(Rect.fromCenter(center: kaaba, width: 22, height: 22), Paint()..color = const Color(0xFF1B1B1B));
    canvas.drawRect(Rect.fromLTWH(kaaba.dx - 11, kaaba.dy - 5, 22, 4), Paint()..color = _gold);
  }

  @override
  bool shouldRepaint(_Dial old) => old.qibla != qibla || old.aligned != aligned;
}
