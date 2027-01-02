import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/settings.dart';
import '../data/verses.dart';
import '../wallpaper/renderer.dart';
import 'editor_screen.dart';
import 'premium_screen.dart';
import '../l10n/l10n.dart';

String _timeLabel(int minutes) => formatClock(minutes ~/ 60, minutes % 60);

class SettingsScreen extends StatelessWidget {
  final AppState state;
  SettingsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.settings;
    final theme = Theme.of(context);
    Widget heading(String t) => Padding(
          padding: EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(t.toUpperCase(),
              style: theme.textTheme.labelMedium?.copyWith(
                  letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Color(0xFF55635D))),
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text(t('Settings'), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Card(
          color: state.isPremium ? Colors.white : const Color(0xFF12201B),
          child: ListTile(
            leading: const Icon(Icons.workspace_premium, color: Color(0xFFC99A3A)),
            title: Text(state.isPremium ? t('Premium is active') : t('Go Premium'),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: state.isPremium ? Colors.black87 : const Color(0xFFF4E3B8))),
            subtitle: state.isPremium
                ? null
                : Text(t('No ads, all backgrounds, move the verse, second translation'), style: const TextStyle(color: Color(0xFFD5DCD8))),
            trailing: Icon(Icons.chevron_right, color: state.isPremium ? null : const Color(0xFFF4E3B8)),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PremiumScreen(state: state))),
          ),
        ),
        heading(t('Language')),
        Card(
          color: Colors.white,
          child: Column(
            children: [
              for (final e in languages.entries)
                ListTile(
                  title: Text(e.value),
                  trailing: s.lang == e.key
                      ? Icon(Icons.check_circle, color: Color(0xFF0B6B52))
                      : Icon(Icons.circle_outlined),
                  selected: s.lang == e.key,
                  onTap: () => state.update((x) => x.lang = e.key),
                ),
            ],
          ),
        ),
        heading(t('Lock screen')),
        Card(
          color: Colors.white,
          child: Column(
            children: [
              SwitchListTile(
                title: Text(t('Show Arabic')),
                value: s.showArabic,
                onChanged: (v) => state.update((x) => x.showArabic = v),
              ),
              SwitchListTile(
                title: Text(t('Change every day')),
                value: s.autoDaily,
                onChanged: state.setAutoDaily,
              ),
              ListTile(
                title: Text(t('Style, photo and text position')),
                subtitle: Text(switch (s.style) {
                  WallStyle.pattern || WallStyle.minimal => t(themeOf(s).name),
                  WallStyle.photo => (s.photoPath ?? '').startsWith('asset:') ? t('Photo') : t('Your photo'),
                }),
                trailing: Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => EditorScreen(state: state),
                )),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(child: Text(t('Apply to'))),
                    SegmentedButton<String>(
                      segments: [
                        for (final g in targets.entries) ButtonSegment(value: g.key, label: Text(t(g.value))),
                      ],
                      selected: {s.target},
                      onSelectionChanged: (v) => state.update((x) => x.target = v.first),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        heading(t('Notifications')),
        Card(
          color: Colors.white,
          child: Column(
            children: [
              SwitchListTile(
                title: Text(t('Daily verse')),
                subtitle: Text(t('Every day at {time}', {'time': _timeLabel(s.verseTime)})),
                value: s.verseNotif,
                onChanged: (v) => state.update((x) => x.verseNotif = v),
              ),
              ListTile(
                enabled: s.verseNotif,
                title: Text(t('Daily verse time')),
                trailing: Text(_timeLabel(s.verseTime)),
                onTap: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: s.verseTime ~/ 60, minute: s.verseTime % 60),
                  );
                  if (t != null) await state.update((x) => x.verseTime = t.hour * 60 + t.minute);
                },
              ),
              SwitchListTile(
                title: Text(t("Jumu'ah reminder")),
                subtitle: Text(t("Fridays at {time} · Surah Al-Kahf", {'time': _timeLabel(s.jumuahTime)})),
                value: s.jumuahNotif,
                onChanged: (v) => state.update((x) => x.jumuahNotif = v),
              ),
              ListTile(
                enabled: s.jumuahNotif,
                title: Text(t("Jumu'ah reminder time")),
                trailing: Text(_timeLabel(s.jumuahTime)),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: s.jumuahTime ~/ 60, minute: s.jumuahTime % 60),
                  );
                  if (picked != null) await state.update((x) => x.jumuahTime = picked.hour * 60 + picked.minute);
                },
              ),
              SwitchListTile(
                title: Text(t('Ramadan reminders')),
                subtitle: Text(t('Sehri reminder 30 minutes before, and at Iftar time')),
                value: state.prayer.ramadanReminders,
                onChanged: (v) => state.updatePrayer((x) => x.ramadanReminders = v),
              ),
              ListTile(
                title: Text(t('Prayer reminders on time')),
                subtitle: Text(t('Turn on "Alarms & reminders" so reminders are not late. Choose which prayers on the Prayer tab with the bell icons.')),
                trailing: Icon(Icons.chevron_right),
                onTap: state.allowExactAlarms,
              ),
            ],
          ),
        ),
        heading(t('About')),
        Card(
          color: Colors.white,
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              [
                for (final e in state.library!.credits.entries)
                  if (e.key == 'ar' || languages.containsKey(e.key)) '${e.key.toUpperCase()}: ${e.value}',
                if (state.photoCredits.isNotEmpty) '\n${t('Photo credits')}: ${state.photoCredits.join(', ')}',
              ].join('\n'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ),
      ],
    );
  }
}
