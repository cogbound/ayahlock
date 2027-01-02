import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../data/verses.dart';
import '../l10n/l10n.dart';
import '../prayer/prayer_calc.dart';
import '../quran/quran.dart';
import '../quran/widgets.dart';
import '../theme.dart';
import '../widgets/balanced_text.dart';
import '../widgets/scene.dart';
import 'editor_screen.dart';
import 'reader_screen.dart';
import 'share_screen.dart';

/// The first tab: the next prayer over its painting, then today's verse.
class TodayScreen extends StatefulWidget {
  final AppState state;
  final VoidCallback? onOpenPrayer;
  final VoidCallback? onOpenQuran;
  const TodayScreen({super.key, required this.state, this.onOpenPrayer, this.onOpenQuran});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  Timer? _tick;
  List<Surah>? _surahs;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    // Keeps "48 min left" and the painting up to date.
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
    Quran.surahs().then((s) {
      if (mounted) setState(() => _surahs = s);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _setNow() async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await state.setNow();
    messenger.showSnackBar(SnackBar(content: Text(error ?? t('Lock screen updated'))));
  }

  void _openEditor() =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditorScreen(state: state)));

  @override
  Widget build(BuildContext context) {
    final verse = state.verse;
    if (verse == null) return const Center(child: CircularProgressIndicator());
    final top = MediaQuery.paddingOf(context).top;
    final headerHeight = 272 + top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: SingleChildScrollView(
        child: Stack(
          children: [
            _header(DateTime.now(), headerHeight, top),
            Padding(
              padding: EdgeInsets.fromLTRB(16, headerHeight - 58, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _verseCard(verse),
                  const SizedBox(height: 12),
                  _continueTile(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- The painting and the next prayer ----

  Widget _header(DateTime now, double height, double top) {
    final p = state.prayer;
    final next = p.hasLocation ? prayerNow(p, now).next : null;
    final scene = next == null ? Scene.forHour(now.hour) : Scene.forPrayer(next.name);
    final streak = state.settings.streakDays;

    return SceneHeader(
      scene: scene,
      height: height,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onOpenPrayer,
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, top + 12, 24, 0),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${weekdayName(now.weekday)}, ${hijriDate(now, p.hijriAdjust)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (p.place.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        const Icon(Icons.location_on_outlined, size: 18, color: Colors.white),
                        const SizedBox(width: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 130),
                          child: Text(
                            p.place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Shrinks a little on narrow phones instead of being cut off.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      next == null ? t('Assalamu alaikum') : '${t(next.name)} ${_shortTime(next.start)}',
                      maxLines: 1,
                      style: const TextStyle(fontSize: 31, fontWeight: FontWeight.w600, height: 1.25),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          next == null
                              ? t('Set your location to see prayer times')
                              : _timeLeft(next.start.difference(now)),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17),
                        ),
                      ),
                      // A quiet count of days in a row; it simply restarts after a missed day.
                      if (streak >= 2)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0x33FFFFFF),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            t('{n} days in a row', {'n': localDigits('$streak')}),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Without the leading zero of Bangla times: "৫:২৩", not "০৫:২৩".
  String _shortTime(DateTime d) => formatTime(d).replaceFirst(RegExp('^০'), '');

  /// "48 min left" or "2 h 5 min left", rounded up so it never says 0 too early.
  String _timeLeft(Duration d) {
    final m = d.isNegative ? 0 : (d.inSeconds / 60).ceil();
    if (m < 60) return t('{n} min left', {'n': localDigits('$m')});
    return t('{h} h {n} min left', {'h': localDigits('${m ~/ 60}'), 'n': localDigits('${m % 60}')});
  }

  // ---- Today's verse ----

  Widget _verseCard(Verse verse) {
    final lang = state.settings.lang;
    final fav = state.isFavorite(verse.ref);
    // Long verses start smaller, so the button stays on the first screen.
    final n = verse.arabic.length;
    final arSize = n > 180 ? 24.0 : n > 110 ? 28.0 : 33.0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: cardShadow,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            state.isPinned ? t('Your pinned verse') : t("Today's verse"),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.green),
          ),
          const SizedBox(height: 4),
          BalancedText(
            verse.arabic,
            textDirection: TextDirection.rtl,
            style: TextStyle(fontFamily: qFont, fontSize: arSize, height: 1.95, wordSpacing: 0, color: C.ink),
          ),
          const SizedBox(height: 8),
          BalancedText(
            verse.translation(lang),
            textDirection: isRtl(lang) ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(fontSize: n > 180 ? 16 : 18, height: 1.5, color: const Color(0xFF2A3D36)),
          ),
          const SizedBox(height: 8),
          Text(
            verse.label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: C.muted),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _action(
                fav ? Icons.favorite : Icons.favorite_border,
                t('Favorite'),
                () => state.toggleFavorite(verse.ref),
                tooltip: fav ? t('Remove from favorites') : t('Add to favorites'),
                color: fav ? C.rose : C.green,
                back: fav ? C.roseTint : C.tint,
              ),
              _action(Icons.share_outlined, t('Share'), () => openShare(context, state, verse)),
              _action(Icons.tune, t('Customize'), _openEditor),
              if (state.isPinned)
                _action(Icons.push_pin_outlined, t('Unpin'), state.unpin,
                    tooltip: t('Unpin and go back to the daily verse')),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            onPressed: state.canSetWallpaper ? _setNow : null,
            child: Text(t('Set as lock screen')),
          ),
          const SizedBox(height: 8),
          Text(
            state.isPinned
                ? t('Pinned: stays until you unpin')
                : state.settings.autoDaily
                    ? t('Changes automatically every day')
                    : t('Daily change is off'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: C.muted),
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap,
          {String? tooltip, Color color = C.green, Color back = C.tint}) =>
      Expanded(
        child: Tooltip(
          message: tooltip ?? label,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(15)),
                  child: Icon(icon, size: 22, color: color),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, color: C.ink),
                ),
              ],
            ),
          ),
        ),
      );

  // ---- Continue reading ----

  Widget _continueTile() {
    final all = _surahs;
    final at = (state.settings.lastRead ?? '').split(':');
    final s = int.tryParse(at.first);
    final v = at.length == 2 ? int.tryParse(at[1]) : null;
    final surah = all != null && s != null && s >= 1 && s <= all.length ? all[s - 1] : null;

    return Material(
      color: Colors.white,
      elevation: 0,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: surah == null ? widget.onOpenQuran : () => openReader(context, state, surah, verse: v),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(13)),
                child: const Icon(Icons.menu_book_outlined, size: 21, color: C.green),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surah == null ? t('Start reading') : t('Continue reading'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500, height: 1.3, color: C.ink),
                    ),
                    if (surah != null)
                      Text(
                        t('{surah}, verse {n}', {'surah': surah.name, 'n': localDigits('${v ?? 1}')}),
                        style: const TextStyle(fontSize: 14, height: 1.3, color: C.muted),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: C.muted),
            ],
          ),
        ),
      ),
    );
  }
}
