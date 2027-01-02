import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../amal/amal.dart';
import '../amal/duas.dart';
import '../app_state.dart';
import '../data/features.dart';
import '../data/verses.dart';
import '../l10n/l10n.dart';
import '../quran/quran.dart';
import '../quran/widgets.dart';
import '../theme.dart';
import '../widgets/balanced_text.dart';
import '../widgets/page_parts.dart';
import '../widgets/scene.dart';
import 'dua_screen.dart';
import 'prayer_calendar_screen.dart';
import 'prayer_record_screen.dart';
import 'share_screen.dart';
import 'stories_screen.dart';
import 'tasbih_screen.dart';

/// Everyday worship: tasbih, duas, stories, Ramadan and the prayer record. No ads here.
class AmalScreen extends StatefulWidget {
  final AppState state;
  final VoidCallback onOpenPrayer;
  const AmalScreen({super.key, required this.state, required this.onOpenPrayer});

  @override
  State<AmalScreen> createState() => _AmalScreenState();
}

class _AmalScreenState extends State<AmalScreen> {
  Verse? _dua;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    // Everyone sees the same dua on the same day.
    final d = duas[dayNumber(DateTime.now()) % duas.length];
    Quran.asVerse(d.surah, d.verse).then((v) {
      if (mounted) setState(() => _dua = v);
    });
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  void _openRamadan() {
    if (state.prayer.hasLocation) {
      _open(PrayerCalendarScreen(state: state));
    } else {
      widget.onOpenPrayer(); // the location is chosen there
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final height = 262 + top;
    final stories = storiesEnabled && state.settings.lang == 'bn';
    final dua = _dua;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: SingleChildScrollView(
        child: Stack(
          children: [
            SceneHeader(
              scene: Scene.morning,
              height: height,
              top: 0.3, // the card below covers the lower part
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, top + 14, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('Amal'),
                        style: const TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w600, height: 1.3, color: Colors.white)),
                    Text(t('Zikr, duas and a small record for every day'),
                        style: const TextStyle(fontSize: 16, height: 1.4, color: Colors.white)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, height - 92, 16, 16),
              child: ListenableBuilder(
                listenable: state.amal,
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _tasbih(state.amal),
                    const SizedBox(height: 12),
                    _pair(
                      _tile(Icons.volunteer_activism_outlined, t('Duas from the Quran'),
                          t('Parents, forgiveness, hardship'), () => _open(DuaScreen(state: state))),
                      stories
                          ? _tile(Icons.auto_stories_outlined, t('Islamic stories'),
                              t('Prophets, companions, hadith'), () => _open(StoriesScreen(state: state)))
                          : _record(state.amal),
                    ),
                    const SizedBox(height: 12),
                    if (stories)
                      _pair(_ramadan(), _record(state.amal))
                    else
                      _ramadan(),
                    if (dua != null) ...[const SizedBox(height: 12), _duaCard(dua)],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pair(Widget a, Widget b) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)],
        ),
      );

  Widget _ramadan() =>
      _tile(Icons.nightlight_outlined, t('Ramadan'), t('Sehri and Iftar for the whole month'), _openRamadan);

  Widget _record(Amal a) => _tile(
        Icons.check_circle_outline,
        t('Prayer record'),
        t('Today {n} / 5', {'n': '${a.prayersOn(DateTime.now())}'}),
        () => _open(PrayerRecordScreen(state: state)),
      );

  Widget _tile(IconData icon, String title, String sub, VoidCallback onTap) => SoftCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconChip(icon),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.3)),
            const SizedBox(height: 2),
            Text(localDigits(sub), style: const TextStyle(fontSize: 14, height: 1.35, color: C.muted)),
          ],
        ),
      );

  Widget _tasbih(Amal a) => SoftCard(
        onTap: () => _open(TasbihScreen(amal: a)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            ProgressRing(
              value: a.count / a.goal,
              size: 76,
              stroke: 7,
              child: FittedBox(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(localDigits('${a.count}'),
                      style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600, height: 1.1, color: C.green)),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('Tasbih'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.3)),
                  Text(zikrLabel(a),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, height: 1.35, color: C.muted)),
                  Text(t('Today {n} times', {'n': localDigits('${a.todayCount()}')}),
                      style: const TextStyle(fontSize: 15, height: 1.35, color: C.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle),
              child: const Icon(Icons.chevron_right, color: Colors.white),
            ),
          ],
        ),
      );

  Widget _duaCard(Verse v) {
    final lang = state.settings.lang;
    final fav = state.isFavorite(v.ref);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('Dua of the day'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.green)),
          const SizedBox(height: 4),
          BalancedText(
            v.arabic,
            textDirection: TextDirection.rtl,
            style: TextStyle(
                fontFamily: qFont, fontSize: v.arabic.length > 260 ? 22 : 26, height: 1.95, wordSpacing: 0, color: C.ink),
          ),
          const SizedBox(height: 6),
          BalancedText(
            v.translation(lang),
            textDirection: isRtl(lang) ? TextDirection.rtl : TextDirection.ltr,
            style: const TextStyle(fontSize: 16, height: 1.5, color: Color(0xFF2A3D36)),
          ),
          const SizedBox(height: 6),
          Text(v.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: C.muted)),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: fav ? t('Remove from favorites') : t('Add to favorites'),
                onPressed: () => state.toggleFavoriteVerse(v),
                icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? C.rose : C.green),
              ),
              IconButton(
                tooltip: t('Share'),
                onPressed: () => openShare(context, state, v),
                icon: const Icon(Icons.share_outlined, color: C.green),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
