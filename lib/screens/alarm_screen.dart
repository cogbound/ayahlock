import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../notifications/notifier.dart';
import '../notifications/ringing.dart';
import '../theme.dart';

/// Fills the screen while a prayer alarm rings, also over the locked phone.
/// Two large buttons, so it can be used half asleep.
class AlarmScreen extends StatefulWidget {
  final RingingAlarm alarm;
  const AlarmScreen({super.key, required this.alarm});

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    // Keeps the clock right, and leaves when the alarm was stopped elsewhere
    // or ended by itself.
    _tick = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      setState(() {});
      Notifier.checkRinging();
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    const big = TextStyle(fontFamily: appFont, fontSize: 21, fontWeight: FontWeight.w600);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: const Color(0xFF0B2B25),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  // Shrinks on small phones, so the buttons always fit.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: const Alignment(0, -0.55),
                    child: Column(
                      children: [
                        Text(
                          formatClock(now.hour, now.minute).replaceFirst(RegExp('^০'), ''),
                          style: const TextStyle(
                              fontSize: 88, height: 1.15, fontWeight: FontWeight.w500, color: Colors.white),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.alarm.title,
                          style: const TextStyle(
                              fontSize: 36, height: 1.3, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.alarm.body,
                          style: const TextStyle(fontSize: 19, height: 1.4, color: Color(0xDBFFFFFF)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(68),
                    backgroundColor: Colors.white,
                    foregroundColor: C.deep,
                    textStyle: big,
                  ),
                  onPressed: () => Notifier.stopRinging(),
                  child: Text(t('Stop')),
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(68),
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Color(0x8CFFFFFF), width: 1.5),
                    textStyle: big,
                  ),
                  onPressed: () => Notifier.stopRinging(snoozeIt: true),
                  child: Text(t('Snooze {n} min', {'n': localDigits('10')})),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
