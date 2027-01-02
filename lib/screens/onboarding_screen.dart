import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/features.dart';
import '../data/verses.dart';
import '../l10n/l10n.dart';
import '../prayer/cities.dart';

const _green = Color(0xFF0F6B55);
const _muted = Color(0xFF52655E);

/// First launch: choose language, set prayer location, allow notifications.
class OnboardingScreen extends StatefulWidget {
  final AppState state;
  const OnboardingScreen({super.key, required this.state});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int step = 0;
  bool busy = false;

  AppState get state => widget.state;

  void _next() => setState(() => step++);

  Future<void> _useGps() async {
    setState(() => busy = true);
    final error = await state.locateWithGps();
    if (!mounted) return;
    setState(() => busy = false);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    } else {
      _next();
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
            ListTile(title: Text(t('Choose your city'), style: const TextStyle(fontWeight: FontWeight.w700))),
            for (final c in cities)
              ListTile(
                title: Text(c.name),
                trailing: Text(c.country, style: const TextStyle(color: _muted)),
                onTap: () => Navigator.of(context).pop(c),
              ),
          ],
        ),
      ),
    );
    if (city == null) return;
    await state.chooseCity(city);
    if (mounted) _next();
  }

  Future<void> _finish({bool allow = false}) async {
    setState(() => busy = true);
    if (allow) await state.allowNotifications();
    await state.finishOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700);
    const body = TextStyle(color: _muted, fontSize: 16, height: 1.4);
    final big = FilledButton.styleFrom(minimumSize: const Size.fromHeight(54));
    final bigOutline = OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54));

    final pages = <Widget>[
      // 1. Language
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.auto_stories_outlined, size: 56, color: _green),
          const SizedBox(height: 16),
          Text('Choose your language', textAlign: TextAlign.center, style: title),
          const SizedBox(height: 6),
          const Text('ভাষা বেছে নিন${hindiEnabled ? ' · भाषा चुनें' : ''} · زبان منتخب کریں', textAlign: TextAlign.center, style: body),
          const SizedBox(height: 28),
          for (final e in languages.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton(
                style: bigOutline,
                onPressed: () async {
                  await state.update((s) => s.lang = e.key);
                  _next();
                },
                child: Text(e.value, style: const TextStyle(fontSize: 18)),
              ),
            ),
        ],
      ),

      // 2. Prayer location
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.mosque_outlined, size: 56, color: _green),
          const SizedBox(height: 16),
          Text(t('A new Quran verse on your lock screen every day'), textAlign: TextAlign.center, style: body),
          const SizedBox(height: 28),
          Text(t('Prayer times'), textAlign: TextAlign.center, style: title),
          const SizedBox(height: 8),
          Text(t('Set your location to get prayer times and reminders.'), textAlign: TextAlign.center, style: body),
          const SizedBox(height: 6),
          Text(t('Your location is only used on your phone to calculate the times.'),
              textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 13)),
          const SizedBox(height: 28),
          FilledButton.icon(
            style: big,
            onPressed: busy ? null : _useGps,
            icon: busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location),
            label: Text(t('Use my location')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: bigOutline,
            onPressed: busy ? null : _pickCity,
            icon: const Icon(Icons.location_city),
            label: Text(t('Choose a city')),
          ),
          const SizedBox(height: 6),
          TextButton(onPressed: busy ? null : _next, child: Text(t('Skip'))),
        ],
      ),

      // 3. Notifications
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.notifications_active_outlined, size: 56, color: _green),
          const SizedBox(height: 16),
          Text(t('Stay reminded'), textAlign: TextAlign.center, style: title),
          const SizedBox(height: 8),
          Text(t("Get today's verse each morning and a reminder when each prayer begins."),
              textAlign: TextAlign.center, style: body),
          const SizedBox(height: 28),
          FilledButton(
            style: big,
            onPressed: busy ? null : () => _finish(allow: true),
            child: Text(t('Allow notifications')),
          ),
          const SizedBox(height: 6),
          TextButton(onPressed: busy ? null : () => _finish(), child: Text(t('Not now'))),
        ],
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < pages.length; i++)
                    Container(
                      width: i == step ? 22 : 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i <= step ? _green : const Color(0xFFD5DCD8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: pages[step],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
