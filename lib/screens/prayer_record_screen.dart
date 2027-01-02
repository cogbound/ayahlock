import 'package:flutter/material.dart';

import '../amal/amal.dart';
import '../app_state.dart';
import '../l10n/l10n.dart';
import '../prayer/prayer_calc.dart';
import '../theme.dart';
import '../widgets/page_parts.dart';
import 'tasbih_screen.dart';

/// The user ticks the prayers they have prayed. Missed prayers are never
/// pointed out: an empty circle is all there is.
class PrayerRecordScreen extends StatefulWidget {
  final AppState state;
  const PrayerRecordScreen({super.key, required this.state});

  @override
  State<PrayerRecordScreen> createState() => _PrayerRecordScreenState();
}

class _PrayerRecordScreenState extends State<PrayerRecordScreen> {
  int _back = 0; // days before today, 0 to 6

  static DateTime _dayBack(int n) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day - n);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final amal = state.amal;
    return Scaffold(
      appBar: greenBar(t('Prayer record')),
      body: ListenableBuilder(
        listenable: Listenable.merge([amal, state]),
        builder: (context, _) => ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 20 + MediaQuery.paddingOf(context).bottom),
          children: [
            _prayers(amal),
            const SizedBox(height: 12),
            _week(amal),
            const SizedBox(height: 12),
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Column(
                children: [
                  _count(Icons.menu_book_outlined, t('Quran reading'),
                      t('Today: {n} verses read', {'n': localDigits('${state.versesReadToday}')})),
                  const Divider(height: 1, color: C.line),
                  _count(Icons.radio_button_checked, t('Tasbih'),
                      t('Today {n} times', {'n': localDigits('${amal.todayCount()}')}),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => TasbihScreen(amal: amal)))),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(t('This record stays only on your phone.'),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: C.muted)),
          ],
        ),
      ),
    );
  }

  Widget _prayers(Amal amal) {
    final day = _dayBack(_back);
    final p = widget.state.prayer;
    final now = DateTime.now();
    final times = p.hasLocation ? prayerDay(p, day).windows : null;

    String side(int i) {
      if (amal.prayed(day, i)) return t('Prayed');
      if (times == null) return '';
      if (times[i].contains(now)) return t('Now');
      return _back == 0 && times[i].start.isAfter(now) ? formatTime(times[i].start) : '';
    }

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_back == 0 ? t("Today's prayers") : weekdayName(day.weekday),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              ),
              Text(localDigits('${amal.prayersOn(day)} / 5'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.green)),
            ],
          ),
          for (var i = 0; i < 5; i++) ...[
            if (i > 0) const Divider(height: 1, color: C.line),
            Semantics(
              checked: amal.prayed(day, i),
              child: InkWell(
                onTap: () => amal.togglePrayer(day, i),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Row(
                    children: [
                      Icon(amal.prayed(day, i) ? Icons.check_circle : Icons.radio_button_unchecked,
                          size: 32, color: amal.prayed(day, i) ? C.green : const Color(0xFF9DB3AA)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(t(prayerKeys[i]), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                      ),
                      Text(side(i), style: const TextStyle(fontSize: 15, color: C.muted)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The last seven days. Tapping a day opens it above, for example to add
  /// last night's Isha.
  Widget _week(Amal amal) => SoftCard(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(t('The last 7 days'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var back = 6; back >= 0; back--)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _back = back),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            ProgressRing(
                              value: amal.prayersOn(_dayBack(back)) / 5,
                              size: 36,
                              stroke: 4,
                              child: Text(localDigits('${amal.prayersOn(_dayBack(back))}'),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.2)),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              child: Text(
                                back == 0 ? t('Today') : weekdayShort(_dayBack(back).weekday),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: back == _back ? FontWeight.w600 : FontWeight.w400,
                                  color: back == _back ? C.green : C.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );

  Widget _count(IconData icon, String title, String sub, {VoidCallback? onTap}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              IconChip(icon, size: 42),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500, height: 1.3)),
                    Text(sub, style: const TextStyle(fontSize: 15, height: 1.3, color: C.muted)),
                  ],
                ),
              ),
              if (onTap != null) const Icon(Icons.chevron_right, color: C.muted),
            ],
          ),
        ),
      );
}
