import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/l10n.dart';
import '../prayer/prayer_calc.dart';
import '../theme.dart';

/// Choose how to be told about one prayer: nothing, a notification or an alarm.
/// [index] is 0 for Fajr to 4 for Isha.
Future<void> showReminderSheet(BuildContext context, AppState state, int index) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => _ReminderSheet(state: state, index: index),
    );

/// "When the prayer begins", "10 min before" or "20 min after".
String offsetLabel(int minutes) => minutes == 0
    ? t('When the prayer begins')
    : t(minutes < 0 ? '{n} min before' : '{n} min after', {'n': localDigits('${minutes.abs()}')});

class _ReminderSheet extends StatefulWidget {
  final AppState state;
  final int index;
  const _ReminderSheet({required this.state, required this.index});

  @override
  State<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<_ReminderSheet> {
  static const _step = 5, _max = 60;
  bool _allowed = true;
  bool _full = true; // may fill the screen of a locked phone
  late final AppLifecycleListener _life;

  AppState get state => widget.state;
  int get i => widget.index;

  @override
  void initState() {
    super.initState();
    _check();
    // The permission is given in the phone's settings, so look again on return.
    _life = AppLifecycleListener(onResume: _check);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final ok = await state.canRingOnTime();
    final full = await state.canFillScreen();
    if (!mounted) return;
    setState(() {
      _allowed = ok;
      _full = full;
    });
  }

  Future<void> _choose({required bool on, required bool alarm}) => state.updatePrayer((p) {
        p.reminders[i] = on;
        p.alarms[i] = alarm;
      });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final p = state.prayer;
          final on = p.reminders[i], alarm = on && p.alarms[i];
          final name = t(adjustablePrayers[i]);
          final offset = p.alarmOffsets[i];

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t('{name} reminder', {'name': name}),
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: C.ink),
                  ),
                  const SizedBox(height: 14),
                  _option(Icons.notifications_off_outlined, t('No reminder'), null, !on,
                      () => _choose(on: false, alarm: false)),
                  _option(Icons.notifications_active_outlined, t('Notification'), t('A message with a short sound'),
                      on && !alarm, () => _choose(on: true, alarm: false)),
                  _option(Icons.alarm, t('Alarm'), t('Rings like an alarm clock until you stop it'), alarm,
                      () => _choose(on: true, alarm: true)),
                  if (alarm) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t('Alarm time'), style: const TextStyle(fontSize: 14, color: C.muted)),
                              Text(offsetLabel(offset),
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: C.ink)),
                            ],
                          ),
                        ),
                        _round(Icons.remove, offset > -_max, () => _move(-_step)),
                        const SizedBox(width: 10),
                        _round(Icons.add, offset < _max, () => _move(_step)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (!_allowed)
                      _ask(t('Android must allow alarms first, or this one may ring late.'), state.allowExactAlarms)
                    else ...[
                      if (!_full) ...[
                        _ask(t('Allow the alarm to fill the screen when the phone is locked.'), state.allowFillScreen),
                        const SizedBox(height: 12),
                      ],
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: C.green,
                          side: const BorderSide(color: Color(0xFFC9D6D0)),
                        ),
                        onPressed: () => state.testAlarm(name),
                        icon: const Icon(Icons.volume_up_outlined, size: 20),
                        label: Text(t('Try it: rings in 5 seconds'), style: const TextStyle(fontSize: 16)),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          );
        },
      );

  void _move(int by) =>
      state.updatePrayer((p) => p.alarmOffsets[i] = (p.alarmOffsets[i] + by).clamp(-_max, _max).toInt());

  /// Something the phone's settings must allow first.
  Widget _ask(String text, Future<void> Function() allow) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        decoration: BoxDecoration(color: C.roseTint, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Expanded(child: Text(text, style: const TextStyle(fontSize: 15, height: 1.4, color: C.ink))),
            TextButton(
              onPressed: () async {
                await allow();
                await _check();
              },
              child: Text(t('Allow'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.rose)),
            ),
          ],
        ),
      );

  Widget _round(IconData icon, bool enabled, VoidCallback onTap) => IconButton.filled(
        style: IconButton.styleFrom(backgroundColor: C.tint, foregroundColor: C.green, fixedSize: const Size(48, 48)),
        onPressed: enabled ? onTap : null,
        icon: Icon(icon),
      );

  Widget _option(IconData icon, String title, String? sub, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(
          selected: selected,
          button: true,
          child: Material(
            color: selected ? C.tint : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: selected ? C.green : C.line, width: selected ? 1.5 : 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
                child: Row(
                  children: [
                    Icon(icon, size: 24, color: selected ? C.green : C.muted),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500, height: 1.3, color: C.ink)),
                          if (sub != null)
                            Text(sub, style: const TextStyle(fontSize: 14, height: 1.35, color: C.muted)),
                        ],
                      ),
                    ),
                    if (selected) const Icon(Icons.check_circle, size: 22, color: C.green),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
