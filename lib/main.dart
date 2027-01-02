import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:workmanager/workmanager.dart';

import 'app_state.dart';
import 'data/settings.dart';
import 'l10n/l10n.dart';
import 'notifications/notifier.dart';
import 'notifications/ringing.dart';
import 'premium/ads.dart';
import 'screens/alarm_screen.dart';
import 'screens/amal_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/prayer_screen.dart';
import 'screens/quran_home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/today_screen.dart';
import 'theme.dart';
import 'wallpaper/service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (isAndroidDevice) {
    await Workmanager().initialize(callbackDispatcher);
  }
  final state = AppState();
  // When an alarm opened the app, its page is the first thing to show.
  await Notifier.checkRinging().timeout(const Duration(seconds: 2), onTimeout: () {});
  if (ringing.value != null) L.lang = (await AppSettings.load()).lang;
  runApp(DailyVerseApp(state: state));
  await state.init();
  await setUpAds();
}

class DailyVerseApp extends StatelessWidget {
  final AppState state;
  const DailyVerseApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    // Rebuilds when the language changes, so the whole app switches at once
    // (Urdu also switches the layout to right-to-left).
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'Ayahlock',
        debugShowCheckedModeBanner: false,
        locale: Locale(state.settings.lang),
        supportedLocales: const [Locale('en'), Locale('bn'), Locale('hi'), Locale('ur')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: appTheme(),
        builder: (context, child) => ValueListenableBuilder<RingingAlarm?>(
          valueListenable: ringing,
          builder: (context, alarm, _) => Stack(
            children: [
              ExcludeSemantics(excluding: alarm != null, child: child ?? const SizedBox.shrink()),
              if (alarm != null) Positioned.fill(child: ExcludeFocus(child: AlarmScreen(alarm: alarm))),
            ],
          ),
        ),
        home: HomeShell(state: state),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  final AppState state;
  const HomeShell({super.key, required this.state});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;
  // Counts the day as active when the app comes back to the front.
  late final AppLifecycleListener _life = AppLifecycleListener(onResume: () {
    widget.state.markActive();
    Notifier.checkRinging();
  });

  @override
  void initState() {
    super.initState();
    _life; // start listening
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    if (!s.ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!s.settings.onboarded) return OnboardingScreen(state: s);

    final pages = [
      TodayScreen(
        state: s,
        onOpenPrayer: () => setState(() => tab = 2),
        onOpenQuran: () => setState(() => tab = 1),
      ),
      QuranHomeScreen(state: s),
      PrayerScreen(state: s),
      AmalScreen(state: s, onOpenPrayer: () => setState(() => tab = 2)),
      SettingsScreen(state: s),
    ];
    return Scaffold(
      // The paintings on Today and Amal run up behind the status bar.
      body: SafeArea(top: tab != 0 && tab != 3, child: pages[tab]),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Small banner for free users, only on Prayer and Settings: never
          // beside a verse, on the welcome flow, or for Premium.
          AdBanner(show: !s.isPremium && (tab == 2 || tab == 4)),
          NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [
              NavigationDestination(icon: const Icon(Icons.wb_twilight_outlined), label: t('Today')),
              NavigationDestination(icon: const Icon(Icons.menu_book_outlined), label: t('Quran')),
              NavigationDestination(icon: const Icon(Icons.mosque_outlined), label: t('Prayer')),
              NavigationDestination(icon: const Icon(Icons.volunteer_activism_outlined), label: t('Amal')),
              NavigationDestination(icon: const Icon(Icons.tune), label: t('Settings')),
            ],
          ),
        ],
      ),
    );
  }
}
