import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:workmanager/workmanager.dart';

import 'app_state.dart';
import 'l10n/l10n.dart';
import 'screens/favorites_screen.dart';
import 'premium/ads.dart';
import 'screens/onboarding_screen.dart';
import 'screens/prayer_screen.dart';
import 'screens/quran_home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/today_screen.dart';
import 'wallpaper/service.dart';

const brandGreen = Color(0xFF0B6B52);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (isAndroidDevice) {
    await Workmanager().initialize(callbackDispatcher);
  }
  final state = AppState();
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
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: brandGreen),
          scaffoldBackgroundColor: const Color(0xFFF4F6F5),
          useMaterial3: true,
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
  late final AppLifecycleListener _life = AppLifecycleListener(onResume: () => widget.state.markActive());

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
      TodayScreen(state: s, onOpenPrayer: () => setState(() => tab = 2)),
      QuranHomeScreen(state: s),
      PrayerScreen(state: s),
      FavoritesScreen(state: s),
      SettingsScreen(state: s),
    ];
    return Scaffold(
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Small banner for free users. Never on the welcome flow, the Quran tab,
          // the Quran reader, or for Premium.
          AdBanner(show: !s.isPremium && tab != 1),
          NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.auto_stories_outlined), label: t('Today')),
          NavigationDestination(icon: const Icon(Icons.menu_book_outlined), label: t('Quran')),
          NavigationDestination(icon: const Icon(Icons.access_time), label: t('Prayer')),
          NavigationDestination(icon: const Icon(Icons.favorite_border), label: t('Favorites')),
          NavigationDestination(icon: const Icon(Icons.settings_outlined), label: t('Settings')),
        ],
      ),
        ],
      ),
    );
  }
}
