import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/l10n.dart';
import '../prayer/prayer_calc.dart';

const _green = Color(0xFF0B6B52);
const _muted = Color(0xFF55635D);
const _cream = Color(0xFFF6F1E4);
const _gold = Color(0xFFE9CF8F);
const _goldDeep = Color(0xFFA9792B);
const _rowHeight = 60.0;

/// One icon per column: Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha.
const _columns = [
  ('Fajr', Icons.nights_stay_outlined),
  ('Sunrise', Icons.wb_twilight),
  ('Dhuhr', Icons.wb_sunny_outlined),
  ('Asr', Icons.light_mode_outlined),
  ('Maghrib', Icons.wb_twilight),
  ('Isha', Icons.bedtime_outlined),
];

/// Prayer times for every day of a month.
class PrayerCalendarScreen extends StatefulWidget {
  final AppState state;
  const PrayerCalendarScreen({super.key, required this.state});

  @override
  State<PrayerCalendarScreen> createState() => _PrayerCalendarScreenState();
}

class _PrayerCalendarScreenState extends State<PrayerCalendarScreen> {
  final _scroll = ScrollController();
  late DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToToday());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool get _isThisMonth {
    final now = DateTime.now();
    return month.year == now.year && month.month == now.month;
  }

  void _scrollToToday() {
    if (!_isThisMonth || !_scroll.hasClients) return;
    final target = math.max(0.0, (DateTime.now().day - 3) * _rowHeight);
    _scroll.jumpTo(math.min(target, _scroll.position.maxScrollExtent));
  }

  void _changeMonth(int delta) {
    setState(() => month = DateTime(month.year, month.month + delta));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _backToToday() {
    setState(() => month = DateTime(DateTime.now().year, DateTime.now().month));
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToToday());
  }

  String _clock(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return localDigits('$h:${t.minute.toString().padLeft(2, '0')}');
  }

  /// e.g. "Jumada al-Ula – Jumada al-Akhirah 1448"
  String _hijriRange(int adjust) {
    final first = hijriOf(month, adjust);
    final last = hijriOf(DateTime(month.year, month.month + 1, 0), adjust);
    if (first.month == last.month) {
      return localDigits('${hijriMonthName(first.month)} ${first.year}');
    }
    final start = first.year == last.year ? hijriMonthName(first.month) : '${hijriMonthName(first.month)} ${first.year}';
    return localDigits('$start – ${hijriMonthName(last.month)} ${last.year}');
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.state.prayer;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;

    return Scaffold(
      appBar: AppBar(
        title: Text(t('Prayer times')),
        actions: [
          if (!_isThisMonth)
            TextButton(onPressed: _backToToday, child: Text(t('Today'))),
        ],
      ),
      body: Column(
        children: [
          // Month header
          Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F4A3B), Color(0xFF0B2E26)],
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: t('Previous month'),
                  onPressed: () => _changeMonth(-1),
                  icon: const Icon(Icons.chevron_left, color: _cream),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text('${monthName(month.month)} ${localDigits('${month.year}')}',
                          style: const TextStyle(color: _cream, fontSize: 22, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(_hijriRange(p.hijriAdjust),
                          textAlign: TextAlign.center, style: const TextStyle(color: _gold, fontSize: 13)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: t('Next month'),
                  onPressed: () => _changeMonth(1),
                  icon: const Icon(Icons.chevron_right, color: _cream),
                ),
              ],
            ),
          ),

          // Column headers with icons
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFE3F0EB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const SizedBox(width: 56),
                for (final (name, icon) in _columns)
                  Expanded(
                    child: Column(
                      children: [
                        Icon(icon, size: 18, color: _green),
                        const SizedBox(height: 2),
                        Text(t(name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _green)),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // Legend
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                _legendDot(_green),
                Text(t('Today'), style: const TextStyle(fontSize: 12, color: _muted)),
                const SizedBox(width: 16),
                _legendDot(const Color(0xFFE9C46A)),
                Text(t("Friday (Jumu'ah)"), style: const TextStyle(fontSize: 12, color: _muted)),
              ],
            ),
          ),

          // Days
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              // Extra room so the last day isn't hidden behind the phone's navigation bar.
              padding: EdgeInsets.fromLTRB(12, 4, 12, 24 + MediaQuery.paddingOf(context).bottom),
              itemExtent: _rowHeight,
              itemCount: daysInMonth,
              itemBuilder: (context, i) {
                final date = DateTime(month.year, month.month, i + 1);
                final times = prayerTimesFor(p, date);
                final isToday = date == today;
                final isPast = date.isBefore(today);
                final isFriday = date.weekday == DateTime.friday;
                final hijri = hijriOf(date, p.hijriAdjust);

                final textColor = isToday ? Colors.white : (isPast ? const Color(0xFF9AA5A0) : Colors.black87);
                final subColor = isToday ? _gold : (isFriday ? _goldDeep : _muted);

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isToday ? _green : (isFriday ? const Color(0xFFFBF3E0) : Colors.white),
                      borderRadius: BorderRadius.circular(12),
                      border: isToday
                          ? null
                          : Border.all(color: isFriday ? const Color(0xFFEBD7A8) : const Color(0xFFE6ECE9)),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 56,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(localDigits('${date.day}'),
                                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: textColor, height: 1.1)),
                              Text('${weekdayShort(date.weekday)} · ${localDigits('${hijri.day}')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 10.5,
                                      color: subColor,
                                      fontWeight: isFriday ? FontWeight.w700 : FontWeight.w500)),
                            ],
                          ),
                        ),
                        for (final e in times)
                          Expanded(
                            child: Text(
                              _clock(e.time),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                                color: textColor,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color c) => Container(
        width: 10,
        height: 10,
        margin: const EdgeInsetsDirectional.only(end: 6),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(5)),
      );
}
