import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../amal/amal.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets/page_parts.dart';

/// The chosen phrase: the user's own words if they wrote some.
String zikrLabel(Amal a) =>
    a.zikr == zikrKeys.length - 1 && a.ownZikr.isNotEmpty ? a.ownZikr : t(zikrKeys[a.zikr]);

/// A tasbih counter. The whole middle of the page counts, so there is no need to look.
class TasbihScreen extends StatelessWidget {
  final Amal amal;
  const TasbihScreen({super.key, required this.amal});

  static const _goals = [33, 99, 100];

  void _tap() {
    final done = amal.tap();
    if (!amal.vibrate) return;
    done ? HapticFeedback.vibrate() : HapticFeedback.lightImpact();
  }

  Future<void> _own(BuildContext context) async {
    final text = await _ask(context, t('Your own zikr'), amal.ownZikr);
    if (text != null && text.isNotEmpty) amal.setZikr(zikrKeys.length - 1, own: text);
  }

  Future<void> _ownGoal(BuildContext context) async {
    final text = await _ask(context, t('Your own goal'), '', number: true);
    final n = int.tryParse(_latin(text ?? ''));
    if (n != null && n > 0) amal.setGoal(n);
  }

  /// Bangla or Urdu digits typed on the phone's keyboard, as 0-9.
  static String _latin(String s) => String.fromCharCodes(s.trim().runes.map((r) {
        for (final zero in [0x09E6, 0x06F0, 0x0660]) {
          if (r >= zero && r <= zero + 9) return 0x30 + r - zero;
        }
        return r;
      }));

  Future<String?> _ask(BuildContext context, String title, String value, {bool number = false}) {
    final c = TextEditingController(text: value);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: number ? 5 : 60,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          onSubmitted: (v) => Navigator.pop(context, v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: Text(t('OK'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: amal,
        builder: (context, _) => Scaffold(
          appBar: greenBar(t('Tasbih'), actions: [
            IconButton(
              tooltip: amal.vibrate ? t('Turn vibration off') : t('Turn vibration on'),
              onPressed: amal.toggleVibrate,
              icon: Icon(amal.vibrate ? Icons.vibration : Icons.smartphone),
            ),
            const SizedBox(width: 8),
          ]),
          body: Column(
            children: [
              ChipRow(
                labels: [
                  for (var i = 0; i < zikrKeys.length - 1; i++) t(zikrKeys[i]),
                  amal.ownZikr.isEmpty ? t('My own') : amal.ownZikr,
                ],
                selected: amal.zikr,
                onSelected: (i) => i == zikrKeys.length - 1 ? _own(context) : amal.setZikr(i),
              ),
              Expanded(child: _counter()),
              _bottom(context),
            ],
          ),
        ),
      );

  Widget _counter() => Semantics(
        button: true,
        label: t('Tap anywhere here'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _tap(), // counts at once, even when tapping fast
          child: SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    ProgressRing(
                      value: amal.count / amal.goal,
                      size: 264,
                      stroke: 14,
                      child: Padding(
                        padding: const EdgeInsets.all(34),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            children: [
                              Text(localDigits('${amal.count}'),
                                  style: const TextStyle(
                                      fontSize: 88, fontWeight: FontWeight.w600, height: 1.15, color: C.green)),
                              Text(t('out of {n}', {'n': localDigits('${amal.goal}')}),
                                  style: const TextStyle(fontSize: 18, color: C.muted)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(t('Tap anywhere here'), style: const TextStyle(fontSize: 17, color: C.muted)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _bottom(BuildContext context) {
    final own = !_goals.contains(amal.goal);
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: cardShadow,
      ),
      padding: EdgeInsets.fromLTRB(20, 18, 20, 18 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(t('Today {n} times', {'n': localDigits('${amal.todayCount()}')}),
                    style: const TextStyle(fontSize: 16)),
              ),
              Text(t('All time {n}', {'n': localDigits('${amal.total}')}),
                  style: const TextStyle(fontSize: 16, color: C.muted)),
            ],
          ),
          const SizedBox(height: 14),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (final g in _goals) ButtonSegment(value: g, label: Text(localDigits('$g'))),
              ButtonSegment(value: 0, label: Text(own ? localDigits('${amal.goal}') : t('Other'))),
            ],
            selected: {own ? 0 : amal.goal},
            emptySelectionAllowed: true, // lets "Other" be tapped again to change it
            onSelectionChanged: (v) {
              final g = v.isEmpty ? (own ? 0 : amal.goal) : v.first;
              if (g == 0) {
                _ownGoal(context);
              } else if (g != amal.goal) {
                amal.setGoal(g);
              }
            },
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  onPressed: amal.count == 0 ? null : amal.undo,
                  icon: const Icon(Icons.undo, size: 20),
                  label: Text(t('Take one back')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  onPressed: amal.count == 0 ? null : amal.reset,
                  child: Text(t('Back to zero')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
