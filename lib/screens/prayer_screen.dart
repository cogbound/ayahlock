import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../prayer/bangla_date.dart';
import '../prayer/cities.dart';
import '../prayer/prayer_calc.dart';
import 'prayer_calendar_screen.dart';
import 'qibla_screen.dart';
import '../widgets/reminder_sheet.dart';
import '../l10n/l10n.dart';

const _green = Color(0xFF0F6B55);
const _muted = Color(0xFF52655E);
const _cream = Color(0xFFF6F1E4);
const _gold = Color(0xFFE9CF8F);

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class PrayerScreen extends StatefulWidget {
  final AppState state;
  PrayerScreen({super.key, required this.state});

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  Timer? _tick;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    // Keep the countdown ticking every second.
    _tick = Timer.periodic(Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _useGps() async {
    setState(() => _locating = true);
    final error = await widget.state.locateWithGps();
    if (!mounted) return;
    setState(() => _locating = false);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _pickCity() async {
    final city = await showModalBottomSheet<City>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (context, scroll) => ListView(
          controller: scroll,
          children: [
            ListTile(title: Text(t('Choose your city'), style: TextStyle(fontWeight: FontWeight.w700))),
            for (final c in cities)
              ListTile(
                title: Text(c.name),
                trailing: Text(c.country, style: TextStyle(color: _muted)),
                onTap: () => Navigator.of(context).pop(c),
              ),
          ],
        ),
      ),
    );
    if (city != null) await widget.state.chooseCity(city);
  }

  void _openLocationSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.my_location),
              title: Text(t('Use my location')),
              subtitle: Text(t('Approximate location, stays on your phone')),
              onTap: () {
                Navigator.of(context).pop();
                _useGps();
              },
            ),
            ListTile(
              leading: Icon(Icons.location_city),
              title: Text(t('Choose a city')),
              onTap: () {
                Navigator.of(context).pop();
                _pickCity();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openCalcSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          final p = widget.state.prayer;
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('Calculation'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: p.method,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: t('Method'), border: OutlineInputBorder()),
                    items: [
                      for (final e in methods.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) {
                      if (v != null) widget.state.updatePrayer((x) => x.method = v);
                    },
                  ),
                  SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: Text(t('Asr'))),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(value: true, label: Text(t('Hanafi'))),
                          ButtonSegment(value: false, label: Text(t("Shafi'i"))),
                        ],
                        selected: {p.hanafi},
                        onSelectionChanged: (v) => widget.state.updatePrayer((x) => x.hanafi = v.first),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  Text(t('Adjust minutes to match your mosque'), style: TextStyle(fontWeight: FontWeight.w600)),
                  for (var i = 0; i < adjustablePrayers.length; i++)
                    _stepper(t(adjustablePrayers[i]), t('{n} min', {'n': localDigits('${p.adjust[i] > 0 ? '+' : ''}${p.adjust[i]}')}),
                        () => widget.state.updatePrayer((x) => x.adjust[i] = (x.adjust[i] - 1).clamp(-30, 30).toInt()),
                        () => widget.state.updatePrayer((x) => x.adjust[i] = (x.adjust[i] + 1).clamp(-30, 30).toInt())),
                  SizedBox(height: 8),
                  _stepper(t('Sehri ends'), t('{n} min', {'n': localDigits('${p.sehriAdjust > 0 ? '+' : ''}${p.sehriAdjust}')}),
                      () => widget.state.updatePrayer((x) => x.sehriAdjust = (x.sehriAdjust - 1).clamp(-30, 30).toInt()),
                      () => widget.state.updatePrayer((x) => x.sehriAdjust = (x.sehriAdjust + 1).clamp(-30, 30).toInt())),
                  _stepper(t('Iftar'), t('{n} min', {'n': localDigits('${p.iftarAdjust > 0 ? '+' : ''}${p.iftarAdjust}')}),
                      () => widget.state.updatePrayer((x) => x.iftarAdjust = (x.iftarAdjust - 1).clamp(-30, 30).toInt()),
                      () => widget.state.updatePrayer((x) => x.iftarAdjust = (x.iftarAdjust + 1).clamp(-30, 30).toInt())),
                  SizedBox(height: 8),
                  _stepper(t('Hijri date'), t('{n} day', {'n': localDigits('${p.hijriAdjust > 0 ? '+' : ''}${p.hijriAdjust}')}),
                      () => widget.state.updatePrayer((x) => x.hijriAdjust = (x.hijriAdjust - 1).clamp(-2, 2).toInt()),
                      () => widget.state.updatePrayer((x) => x.hijriAdjust = (x.hijriAdjust + 1).clamp(-2, 2).toInt())),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _stepper(String label, String value, VoidCallback minus, VoidCallback plus) => Row(
        children: [
          Expanded(child: Text(label)),
          IconButton(tooltip: t('Less'), onPressed: minus, icon: Icon(Icons.remove_circle_outline)),
          SizedBox(width: 64, child: Text(value, textAlign: TextAlign.center)),
          IconButton(tooltip: t('More'), onPressed: plus, icon: Icon(Icons.add_circle_outline)),
        ],
      );

  Widget _setup(ThemeData theme) => Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.mosque_outlined, size: 56, color: _green),
            SizedBox(height: 16),
            Text(t('Prayer times for your location'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            SizedBox(height: 8),
            Text(t('Your location is only used on your phone to calculate the times.'),
                textAlign: TextAlign.center, style: TextStyle(color: _muted)),
            SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
              onPressed: _locating ? null : _useGps,
              icon: _locating
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.my_location),
              label: Text(t('Use my location')),
            ),
            SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(52)),
              onPressed: _pickCity,
              icon: Icon(Icons.location_city),
              label: Text(t('Choose a city')),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final p = state.prayer;
    final theme = Theme.of(context);
    if (!p.hasLocation) return _setup(theme);

    final now = DateTime.now();
    final day = prayerDay(p, now);
    final status = prayerNow(p, now);
    final current = status.current;
    // The Bangla calendar date only makes sense when the app is in Bangla.
    final showBangla = state.settings.lang == 'bn';

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // Location
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _locating ? null : _openLocationSheet,
            icon: Icon(p.useGps ? Icons.my_location : Icons.location_on, color: _green),
            label: Text(
              _locating ? t('Finding your location…') : placeLabel(p.place),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: Colors.black87),
            ),
          ),
        ),

        // Dates, sunrise and sunset
        Container(
          padding: EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F4A3B), Color(0xFF0B2E26)],
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(hijriDate(now, p.hijriAdjust),
                        style: TextStyle(color: _cream, fontSize: 18, fontWeight: FontWeight.w700)),
                    SizedBox(height: 4),
                    Text('${weekdayName(now.weekday)}, ${localDigits('${now.day}')} ${monthName(now.month)}',
                        style: TextStyle(color: _cream)),
                    if (showBangla) Text(banglaDate(now), style: TextStyle(color: _gold)),
                  ],
                ),
              ),
              _sunInfo(Icons.wb_twilight, t('Sunrise'), day.sunrise),
              SizedBox(width: 14),
              _sunInfo(Icons.nights_stay_outlined, t('Sunset'), day.sunset),
            ],
          ),
        ),
        SizedBox(height: 12),

        _fastingCard(now),
        SizedBox(height: 12),

        // Current prayer ring + table
        Card(
          color: Colors.white,
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 132,
                      height: 132,
                      child: CustomPaint(
                        painter: _Ring(current?.progress(now) ??
                            1 - status.next.start.difference(now).inSeconds /
                                math.max(1, status.next.start.difference(day.sunrise).inSeconds)),
                        child: Center(
                          child: Text(
                            formatDuration((current?.end ?? status.next.start).difference(now)),
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()]),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(current != null ? t(displayName(current.name, current.start)) : t('No prayer now'),
                              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: _green)),
                          Text(current != null ? t('time left') : t('Dhuhr begins in'),
                              style: TextStyle(color: _muted)),
                          SizedBox(height: 8),
                          Text(t('Next: {name} at {time}', {'name': t(displayName(status.next.name, status.next.start)), 'time': formatTime(status.next.start)}),
                              style: TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                for (var i = 0; i < day.windows.length; i++) _windowRow(i, day.windows[i], current),
              ],
            ),
          ),
        ),
        SizedBox(height: 12),

        // Forbidden and night times
        _infoCard(t('Forbidden times for prayer (approx.)'), [
          (t('Sunrise'), '${formatTime(day.sunrise)} – ${formatTime(day.sunrise.add(Duration(minutes: 15)))}'),
          (t('Midday (zawal)'), '${formatTime(day.dhuhr.subtract(Duration(minutes: 10)))} – ${formatTime(day.dhuhr)}'),
          (t('Sunset'), '${formatTime(day.sunset.subtract(Duration(minutes: 15)))} – ${formatTime(day.sunset)}'),
        ]),
        SizedBox(height: 12),
        _infoCard(t('Night'), [
          (t('Midnight (Isha best before)'), formatTime(day.midnight)),
          (t('Tahajjud (last third begins)'), formatTime(day.lastThird)),
        ]),
        SizedBox(height: 12),

        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => QiblaScreen(state: state))),
          icon: Icon(Icons.explore_outlined),
          label: Text(t('Qibla direction')),
        ),
        SizedBox(height: 10),

        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(48), backgroundColor: Colors.white),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PrayerCalendarScreen(state: state),
                )),
                icon: Icon(Icons.calendar_month),
                label: Text(t('Month')),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(48), backgroundColor: Colors.white),
                onPressed: _openCalcSheet,
                icon: Icon(Icons.tune),
                label: Text(t('Adjust')),
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Text('${methods[p.method] ?? p.method} · ${p.hanafi ? t('Hanafi') : t("Shafi'i")} · ${t('Asr')}',
            textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: _muted)),
      ],
    );
  }

  /// Sehri and Iftar. During Ramadan it is highlighted, with a countdown.
  Widget _fastingCard(DateTime now) {
    final p = widget.state.prayer;
    final today = fastingTimes(p, now);
    final ramadan = isRamadan(now, p.hijriAdjust);

    // What comes next: end of Sehri, Iftar, or tomorrow's Sehri.
    DateTime nextTime;
    String nextLabel;
    if (now.isBefore(today.sehri)) {
      nextTime = today.sehri;
      nextLabel = t('Sehri ends in');
    } else if (now.isBefore(today.iftar)) {
      nextTime = today.iftar;
      nextLabel = t('Iftar in');
    } else {
      nextTime = fastingTimes(p, now.add(const Duration(days: 1))).sehri;
      nextLabel = t('Sehri ends in');
    }

    final fg = ramadan ? _cream : Colors.black87;
    final sub = ramadan ? _gold : _muted;

    Widget item(IconData icon, String label, DateTime time) => Expanded(
          child: Column(
            children: [
              Icon(icon, color: ramadan ? _gold : _green, size: 22),
              const SizedBox(height: 4),
              Text(formatTime(time), style: TextStyle(color: fg, fontSize: 20, fontWeight: FontWeight.w700)),
              Text(label, style: TextStyle(color: sub, fontSize: 12)),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ramadan ? null : Colors.white,
        gradient: ramadan
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF6B4E1F), Color(0xFF2E1D0E)],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: ramadan ? null : Border.all(color: const Color(0xFFE5ECE9)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.dark_mode_outlined, size: 18, color: ramadan ? _gold : _green),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  ramadan
                      ? t('Ramadan {n}', {'n': localDigits('${hijriOf(now, p.hijriAdjust).day}')})
                      : t('Fasting times'),
                  style: TextStyle(color: fg, fontWeight: FontWeight.w700),
                ),
              ),
              if (!ramadan) Text(t('For voluntary fasts too'), style: TextStyle(color: sub, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              item(Icons.nights_stay_outlined, t('Sehri ends'), today.sehri),
              item(Icons.wb_twilight, t('Iftar'), today.iftar),
            ],
          ),
          if (ramadan) ...[
            const SizedBox(height: 12),
            Text('$nextLabel ${formatDuration(nextTime.difference(now))}',
                style: const TextStyle(color: _cream, fontSize: 16, fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()])),
          ],
        ],
      ),
    );
  }

  Widget _sunInfo(IconData icon, String label, DateTime t) => Column(
        children: [
          Icon(icon, color: _gold, size: 22),
          SizedBox(height: 2),
          Text(formatTime(t), style: TextStyle(color: _cream, fontWeight: FontWeight.w600)),
          Text(label, style: TextStyle(color: _gold, fontSize: 12)),
        ],
      );

  Widget _windowRow(int i, PrayerWindow w, PrayerWindow? current) {
    final active = current != null && current.name == w.name && current.start == w.start;
    final color = active ? Colors.white : Colors.black87;
    final p = widget.state.prayer;
    final on = p.reminders[i];
    return Container(
      margin: EdgeInsets.only(top: 6),
      padding: EdgeInsets.fromLTRB(12, 2, 2, 2),
      decoration: BoxDecoration(
        color: active ? _green : Color(0xFFF4F8F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(t(displayName(w.name, w.start)), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color)),
          ),
          Text('${formatTime(w.start)} – ${formatTime(w.end)}',
              style: TextStyle(fontSize: 15, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: color)),
          IconButton(
            tooltip: t('{name} reminder', {'name': t(w.name)}),
            onPressed: () => showReminderSheet(context, widget.state, i),
            icon: Icon(
                !on
                    ? Icons.notifications_off_outlined
                    : p.alarms[i]
                        ? Icons.alarm
                        : Icons.notifications_active,
                size: 20, color: active ? Colors.white : (on ? _green : _muted)),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(String title, List<(String, String)> rows) => Card(
        color: Colors.white,
        margin: EdgeInsets.zero,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w700)),
              SizedBox(height: 6),
              for (final r in rows)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text(r.$1, style: TextStyle(color: _muted))),
                      Text(r.$2, style: TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}

/// Circular progress ring for the current prayer's time.
class _Ring extends CustomPainter {
  final double progress;
  _Ring(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.08;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    canvas.drawArc(rect, 0, math.pi * 2, false,
        Paint()
          ..color = Color(0xFFE3E9E6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress.clamp(0.0, 1.0), false,
        Paint()
          ..color = _green
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke);
  }

  @override
  bool shouldRepaint(_Ring old) => old.progress != progress;
}

/// Stored place names are English; show them in the app's language.
String placeLabel(String place) {
  if (place == 'Current location') return t('Current location');
  if (place.startsWith('Near ')) return t('Near {city}', {'city': place.substring(5)});
  return place;
}
