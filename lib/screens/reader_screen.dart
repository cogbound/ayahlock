import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../data/features.dart';
import '../data/verses.dart';
import '../l10n/l10n.dart';
import '../quran/quran.dart';
import '../quran/widgets.dart';
import 'premium_screen.dart';
import 'share_screen.dart';

Future<void> openReader(BuildContext context, AppState state, Surah surah, {int? verse}) =>
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(state: state, surah: surah, verse: verse),
    ));

/// Reads one surah. No ads are shown here.
class ReaderScreen extends StatefulWidget {
  final AppState state;
  final Surah surah;
  final int? verse; // scroll to this verse when opened
  const ReaderScreen({super.key, required this.state, required this.surah, this.verse});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final _scroll = ScrollController();
  final _built = <int, BuildContext>{}; // verse number -> its card, while on screen
  final _openNotes = <int>{};
  List<QuranVerse>? _verses;
  List<QuranVerse>? _second;
  List<Surah> _all = const [];
  String? _bismillah;
  String? _loadedKey;
  int _current = 1; // verse at the top of the screen
  int? _selected; // verse whose menu is open
  bool _chosePosition = false; // the user picked "Continue here" themselves

  AppState get state => widget.state;
  ReaderPalette get _p => readerPalettes[state.settings.quranTheme] ?? readerPalettes['light']!;
  final _seen = <int>{}; // verses that reached the top of the screen, for "read today"

  @override
  void initState() {
    super.initState();
    _current = widget.verse ?? 1;
    _seen.add(_current);
    state.addListener(_onState);
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    state.removeListener(_onState);
    _scroll.dispose();
    final read = _seen.length;
    Future(() => state.addVersesRead(read));
    if (!_chosePosition) {
      final ref = '${widget.surah.n}:$_current';
      // Saved after this screen is gone, so the rest of the app can redraw safely.
      Future(() => state.setLastRead(ref));
    }
    super.dispose();
  }

  String? get _tr2 {
    final s = state.settings;
    if (!s.quranShowTr || !state.isPremium) return null;
    final l = s.quranTr2;
    return l == null || l == s.lang ? null : l;
  }

  String _key() => '${state.settings.quranShowTr ? state.settings.lang : '-'}|${_tr2 ?? '-'}';

  void _onState() {
    if (!mounted) return;
    if (_key() != _loadedKey) {
      _load();
    } else {
      setState(() {});
    }
  }

  Future<void> _load() async {
    final key = _key();
    _loadedKey = key;
    final lang = state.settings.quranShowTr ? state.settings.lang : null;
    final tr2 = _tr2;
    final all = await Quran.surahs();
    final verses = await Quran.surah(widget.surah.n, lang);
    final second = tr2 == null ? null : await Quran.surah(widget.surah.n, tr2);
    final bism = widget.surah.hasBismillahHeading ? await Quran.bismillah() : null;
    if (!mounted || key != _loadedKey) return;
    final first = _verses == null;
    setState(() {
      _all = all;
      _verses = verses;
      _second = second;
      _bismillah = bism;
    });
    final target = widget.verse;
    if (first && target != null && target > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpTo(target));
    }
  }

  /// Scrolls to a verse that may not be built yet: jump near it by the average
  /// card height, then line it up exactly once it is built.
  Future<void> _jumpTo(int verse) async {
    for (var attempt = 0; attempt < 10 && mounted; attempt++) {
      final ctx = _built[verse];
      if (ctx != null && ctx.mounted) {
        await Scrollable.ensureVisible(ctx, alignment: 0.02, duration: const Duration(milliseconds: 200));
        return;
      }
      if (_scroll.hasClients) {
        final max = _scroll.position.maxScrollExtent;
        final guess = 200 + (verse - 1) * _averageHeight();
        _scroll.jumpTo(guess.clamp(0.0, max));
      }
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  double _averageHeight() {
    var total = 0.0;
    var n = 0;
    for (final ctx in _built.values) {
      final box = ctx.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        total += box.size.height;
        n++;
      }
    }
    return n == 0 ? 220 : total / n;
  }

  void _onScroll() {
    if (!mounted || !_scroll.hasClients) return;
    final verses = _verses;
    if (verses == null) return;
    final topLimit = MediaQuery.of(context).padding.top + kToolbarHeight + 24;
    int? best;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 4) {
      best = verses.length;
    } else {
      _built.forEach((n, ctx) {
        final box = ctx.findRenderObject();
        if (box is! RenderBox || !box.attached || !box.hasSize) return;
        final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
        if (bottom > topLimit && (best == null || n < best!)) best = n;
      });
    }
    final b = best;
    if (b != null && b != _current) {
      _seen.add(b);
      setState(() => _current = b);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = state.settings;
    final surah = widget.surah;
    final verses = _verses;
    final second = _second;
    final p = _p;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bar,
        surfaceTintColor: p.bar,
        foregroundColor: p.text,
        systemOverlayStyle: p.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${localDigits('${surah.n}')} · ${surah.name}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
            Text(surahSubtitle(surah),
                overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: p.muted)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: _TranslationToggle(
              label: trLabel[s.lang] ?? 'EN',
              on: s.quranShowTr,
              offColor: p.card,
              offText: p.text,
              onTap: () => state.updateReader((x) => x.quranShowTr = !x.quranShowTr),
            ),
          ),
          IconButton(
            tooltip: t('Reading settings'),
            onPressed: _openSettings,
            icon: Text('Aa', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.text)),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: p.line),
        ),
      ),
      body: verses == null
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              itemCount: verses.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) return _header();
                final v = verses[i - 1];
                return _Tracked(
                  key: ValueKey(v.n),
                  n: v.n,
                  registry: _built,
                  child: _verseCard(v, second == null ? null : second[i - 1]),
                );
              },
            ),
      bottomNavigationBar: _bottomBar(),
    );
  }

  Widget _header() {
    final surah = widget.surah;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      decoration: BoxDecoration(gradient: qHeaderGradient, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          Text(surah.ar,
              textDirection: TextDirection.rtl,
              // Tall line height: the app theme's default (1.43) is too tight for this
              // font, whose lowest letters (e.g. ج) would touch the next line.
              style: const TextStyle(fontFamily: qFont, fontSize: 34, height: 2.4, color: Color(0xFFF4E3B8))),
          const SizedBox(height: 2),
          Text(
            '${t('Surah')} ${surah.name} · ${surah.meaning}'.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, letterSpacing: 1, color: Color(0xFFE9CF8F)),
          ),
          if (_bismillah != null) ...[
            const SizedBox(height: 12),
            Text(_bismillah!,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: qFont, fontSize: 24, height: 1.8, color: Color(0xFFF6F1E4))),
          ],
        ],
      ),
    );
  }

  Widget _verseCard(QuranVerse v, QuranVerse? second) {
    final s = state.settings;
    final marked = state.isBookmarked(v.ref);
    final selected = _selected == v.n;
    final p = _p;
    final trStyle = TextStyle(fontSize: s.quranTr, height: 1.6, color: p.tr);
    final dir = isRtl(s.lang) ? TextDirection.rtl : TextDirection.ltr;
    final tr2 = _tr2;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: marked || selected ? p.tint : p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? p.accent : (marked ? p.tintBorder : p.cardBorder),
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openActions(v),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    StarBadge(v.n, size: 32, fill: p.card, stroke: qGold, textColor: p.badgeText),
                    const Spacer(),
                    if (marked) Icon(Icons.bookmark, size: 18, color: p.accent),
                    const SizedBox(width: 4),
                    const Icon(Icons.more_horiz, size: 18, color: qFaint),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  v.arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontFamily: qFont, fontSize: s.quranAr, height: 2.1, color: p.text),
                ),
                if (v.translation != null) ...[
                  const SizedBox(height: 8),
                  Text.rich(
                      translationSpan(displayTranslation(v.translation!), trStyle,
                          markers: s.quranNotes && v.notes != null),
                      textDirection: dir),
                ],
                if (v.defect != null) ...[
                  const SizedBox(height: 8),
                  _defectBox(v, trStyle),
                ],
                if (tr2 != null && second?.translation != null) ...[
                  const SizedBox(height: 8),
                  Text.rich(
                    translationSpan(displayTranslation(second!.translation!),
                        trStyle.copyWith(fontSize: s.quranTr - 1, color: p.muted),
                        markers: false),
                    textDirection: isRtl(tr2) ? TextDirection.rtl : TextDirection.ltr,
                  ),
                ],
                if (s.quranNotes && v.notes != null) ...[
                  const SizedBox(height: 8),
                  _notes(v, dir),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The translation source has a known error in this verse: say so and show English.
  Widget _defectBox(QuranVerse v, TextStyle trStyle) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF6E5),
          border: Border.all(color: const Color(0xFFF0D9A8)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('This translation has an error in its source for this verse, so the English translation is shown instead.'),
              style: const TextStyle(fontSize: 12, color: qGoldText),
            ),
            const SizedBox(height: 6),
            Text.rich(
                translationSpan(displayTranslation(v.fallback ?? ''), trStyle.copyWith(color: const Color(0xFF2E3B35)),
                    markers: false),
                textDirection: TextDirection.ltr),
          ],
        ),
      );

  Widget _notes(QuranVerse v, TextDirection dir) {
    final open = _openNotes.contains(v.n);
    final long = v.notes!.length > 280;
    return GestureDetector(
      onTap: long
          ? () => setState(() {
                if (!_openNotes.remove(v.n)) _openNotes.add(v.n);
              })
          : null,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(color: _p.noteBg, borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              notesSpan(v.notes!.trim(), TextStyle(fontSize: 12.5, height: 1.5, color: _p.muted)),
              textDirection: dir,
              maxLines: long && !open ? 4 : null,
              overflow: long && !open ? TextOverflow.ellipsis : TextOverflow.visible,
            ),
            if (long)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(open ? t('Show less') : t('Read full note'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _p.accent)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar() {
    final surah = widget.surah;
    final total = surah.verses;
    final p = _p;
    return Container(
      decoration: BoxDecoration(color: p.bar, border: Border(top: BorderSide(color: p.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              _navButton(surah.n > 1 ? surah.n - 1 : null, back: true),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: _current / total,
                        minHeight: 6,
                        color: p.accent,
                        backgroundColor: p.line,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t('Verse {n} of {total}', {'n': localDigits('$_current'), 'total': localDigits('$total')}),
                      style: TextStyle(fontSize: 11, color: p.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _navButton(surah.n < 114 ? surah.n + 1 : null, back: false),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navButton(int? target, {required bool back}) => OutlinedButton(
        onPressed: target == null || _all.isEmpty
            ? null
            : () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                  builder: (_) => ReaderScreen(state: state, surah: _all[target - 1]),
                )),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundColor: _p.text,
          side: BorderSide(color: _p.cardBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(target == null
            ? (back ? '‹' : '›')
            : (back ? '‹ ${localDigits('$target')}' : '${localDigits('$target')} ›')),
      );

  Future<void> _openActions(QuranVerse v) async {
    final verse = await Quran.asVerse(v.surah, v.n);
    final sources = await Quran.sources();
    final tafsir = await Tafsir.forLanguage(state.settings.lang);
    if (!mounted) return;
    final before = state.settings.lastRead;
    setState(() => _selected = v.n);
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => _VerseActions(
        state: state,
        surah: widget.surah,
        verse: verse,
        sourceLine: _sourceLine(sources),
        hasTafsir: tafsir != null,
      ),
    );
    if (!mounted) return;
    if (state.settings.lastRead == verse.ref && before != verse.ref) _chosePosition = true;
    setState(() => _selected = null);
    if (action == 'share') await openShare(context, state, verse);
    if (action == 'tafsir' && tafsir != null) await _openTafsir(v.n, tafsir);
  }

  Future<void> _openTafsir(int verse, TafsirInfo info) async {
    final verses = _verses;
    if (verses == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => _TafsirSheet(
        state: state,
        surah: widget.surah,
        verses: verses,
        start: verse,
        info: info,
      ),
    );
  }

  String _sourceLine(Map<String, dynamic> sources) {
    final tr = (sources['translations'] as Map)[state.settings.lang] as Map?;
    final who = tr == null ? '' : '${tr['translator']} · QuranEnc v${tr['version']} · ';
    return '$who${t('Arabic')}: Tanzil Uthmani';
  }

  Future<void> _openSettings() async {
    final sources = await Quran.sources();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      barrierColor: Colors.black12, // keep the verses visible as a live preview
      builder: (_) => _ReaderSettings(state: state, sources: sources),
    );
  }
}

/// Registers a verse card while it is built, so the reader can find it on screen.
class _Tracked extends StatefulWidget {
  final int n;
  final Map<int, BuildContext> registry;
  final Widget child;
  const _Tracked({super.key, required this.n, required this.registry, required this.child});

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  @override
  void initState() {
    super.initState();
    widget.registry[widget.n] = context;
  }

  @override
  void didUpdateWidget(_Tracked old) {
    super.didUpdateWidget(old);
    if (old.n != widget.n) {
      if (identical(widget.registry[old.n], context)) widget.registry.remove(old.n);
      widget.registry[widget.n] = context;
    }
  }

  @override
  void dispose() {
    if (identical(widget.registry[widget.n], context)) widget.registry.remove(widget.n);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _TranslationToggle extends StatelessWidget {
  final String label;
  final bool on;
  final Color offColor;
  final Color offText;
  final VoidCallback onTap;
  const _TranslationToggle(
      {required this.label, required this.on, required this.offColor, required this.offText, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        toggled: on,
        label: t('Show translation'),
        child: Material(
          color: on ? qGreen : offColor,
          shape: const StadiumBorder(side: BorderSide(color: Color(0x33889992))),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, color: on ? Colors.white : offText)),
              ),
            ),
          ),
        ),
      );
}

/// Tap a verse: continue here, bookmark, favorite, pin, share, copy.
/// Pops with true when the user chose Share image.
class _VerseActions extends StatelessWidget {
  final AppState state;
  final Surah surah;
  final Verse verse;
  final String sourceLine;
  final bool hasTafsir;
  const _VerseActions(
      {required this.state,
      required this.surah,
      required this.verse,
      required this.sourceLine,
      required this.hasTafsir});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final lang = state.settings.lang;
        final ref = verse.ref;
        final fav = state.isFavorite(ref);
        final pinned = state.settings.pinnedRef == ref;
        final marked = state.isBookmarked(ref);
        final messenger = ScaffoldMessenger.of(context);

        void done(String msg) {
          Navigator.of(context).pop();
          messenger.showSnackBar(SnackBar(content: Text(msg)));
        }

        final actions = <_Action>[
          _Action(Icons.menu_book, t('Continue here'), true, () async {
            await state.setLastRead(ref);
            done(t('Reading position saved'));
          }),
          _Action(marked ? Icons.bookmark : Icons.bookmark_border, t('Bookmark'), marked,
              () => state.toggleBookmark(ref)),
          _Action(fav ? Icons.favorite : Icons.favorite_border, t('Favorite'), fav,
              () => state.toggleFavoriteVerse(verse)),
          _Action(pinned ? Icons.push_pin : Icons.push_pin_outlined, t('Pin to lock'), pinned, () async {
            if (pinned) {
              await state.unpin();
            } else {
              await state.pinVerse(verse);
              done(t('Pinned to your lock screen'));
            }
          }),
          _Action(Icons.ios_share, t('Share image'), false, () async => Navigator.of(context).pop('share')),
          _Action(Icons.copy_rounded, t('Copy text'), false, () async {
            await Clipboard.setData(ClipboardData(
              text: '${verse.arabic}\n\n${verse.translation(lang)}\n\n— ${surah.name} $ref',
            ));
            done(t('Copied'));
          }),
        ];

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${surah.name} · ${localDigits(ref)}'.toUpperCase(),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: qGreen)),
                const SizedBox(height: 8),
                Text(verse.arabic,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: qFont, fontSize: 22, height: 2.0, color: qInk)),
                const SizedBox(height: 6),
                Text(verse.translation(lang),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    textDirection: isRtl(lang) && verse.texts.containsKey(lang)
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    style: const TextStyle(fontSize: 14, height: 1.55, color: Color(0xFF2E3B35))),
                const SizedBox(height: 14),
                if (hasTafsir) ...[
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: qGreen,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => Navigator.of(context).pop('tafsir'),
                    icon: const Icon(Icons.menu_book_rounded),
                    label: Text(t('Read tafsir')),
                  ),
                  const SizedBox(height: 10),
                ],
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.25,
                  children: [for (final a in actions) _ActionTile(a)],
                ),
                const SizedBox(height: 12),
                Text(sourceLine,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11, height: 1.5, color: qFaint)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Action {
  final IconData icon;
  final String label;
  final bool active;
  final Future<void> Function() onTap;
  _Action(this.icon, this.label, this.active, this.onTap);
}

class _ActionTile extends StatelessWidget {
  final _Action a;
  const _ActionTile(this.a);

  @override
  Widget build(BuildContext context) => Material(
        color: a.active ? qTint : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: a.active ? const Color(0xFFB9DCCD) : qLine),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: a.onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(a.icon, size: 22, color: a.active ? qGreen : qInk),
              const SizedBox(height: 6),
              Text(a.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600, color: a.active ? qGreen : qInk)),
            ],
          ),
        ),
      );
}

/// Font sizes, translation, second translation (Premium) and footnotes.
class _ReaderSettings extends StatelessWidget {
  final AppState state;
  final Map<String, dynamic> sources;
  const _ReaderSettings({required this.state, required this.sources});

  String _translator(String lang) =>
      ((sources['translations'] as Map)[lang] as Map?)?['translator'] as String? ?? '';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final s = state.settings;
        final pro = state.isPremium;
        final others = languages.keys.where((l) => l != s.lang).toList();
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t('Reading settings'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: qInk)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final e in readerPalettes.entries) ...[
                      Expanded(
                        child: _ThemeChip(
                          label: t(e.value.name),
                          palette: e.value,
                          selected: s.quranTheme == e.key,
                          onTap: () => state.updateReader((x) => x.quranTheme = e.key),
                        ),
                      ),
                      if (e.key != readerPalettes.keys.last) const SizedBox(width: 10),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                _slider(t('Arabic size'), s.quranAr, 20, 40, 10, (v) => s.quranAr = v),
                _slider(t('Translation size'), s.quranTr, 12, 22, 10, (v) => s.quranTr = v),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: qLine),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(t('Translation')),
                        subtitle: Text('${languages[s.lang]} · ${_translator(s.lang)}'),
                        value: s.quranShowTr,
                        onChanged: (v) => state.updateReader((x) => x.quranShowTr = v),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        title: Text('${t('Second translation')} ★'),
                        subtitle: Text(pro
                            ? (s.quranTr2 == null || s.quranTr2 == s.lang
                                ? t('Off')
                                : '${languages[s.quranTr2]} · ${_translator(s.quranTr2!)}')
                            : t('Premium')),
                        trailing: pro
                            ? DropdownButton<String>(
                                value: others.contains(s.quranTr2) ? s.quranTr2 : '',
                                underline: const SizedBox.shrink(),
                                items: [
                                  DropdownMenuItem(value: '', child: Text(t('Off'))),
                                  for (final l in others)
                                    DropdownMenuItem(value: l, child: Text(trLabel[l] ?? l)),
                                ],
                                onChanged: (v) =>
                                    state.updateReader((x) => x.quranTr2 = (v == null || v.isEmpty) ? null : v),
                              )
                            : const Icon(Icons.lock_outline, size: 20),
                        onTap: pro
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => PremiumScreen(state: state))),
                      ),
                      if (translatorNotesEnabled) ...[
                        const Divider(height: 1),
                        SwitchListTile(
                          title: Text(t("Translator's footnotes")),
                          value: s.quranNotes,
                          onChanged: (v) => state.updateReader((x) => x.quranNotes = v),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(t('No ads are shown while reading the Quran.'),
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: qFaint)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _slider(String label, double value, double min, double max, int divisions,
      void Function(double) set) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            Text(localDigits(value.round().toString()), style: const TextStyle(color: qMuted)),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: (v) => state.previewReader((_) => set(v)),
          onChangeEnd: (v) => state.updateReader((_) => set(v)),
        ),
      ],
    );
  }
}

class _ThemeChip extends StatelessWidget {
  final String label;
  final ReaderPalette palette;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeChip({required this.label, required this.palette, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: palette.bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? qGreen : palette.cardBorder, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Aa', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.text)),
                Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.muted)),
              ],
            ),
          ),
        ),
      );
}


/// Tafsir of one verse, with the translator's notes, and buttons to move
/// verse by verse without closing the sheet.
class _TafsirSheet extends StatefulWidget {
  final AppState state;
  final Surah surah;
  final List<QuranVerse> verses;
  final int start;
  final TafsirInfo info;
  const _TafsirSheet(
      {required this.state, required this.surah, required this.verses, required this.start, required this.info});

  @override
  State<_TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<_TafsirSheet> {
  late int n = widget.start;
  bool notesTab = false;
  TafsirEntry? entry;
  bool loading = true;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    TafsirEntry? e;
    try {
      e = await Tafsir.entry(widget.info.lang, widget.surah.n, n);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      entry = e;
      loading = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _go(int to) {
    if (to < 1 || to > widget.verses.length) return;
    n = to;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.settings;
    final v = widget.verses[n - 1];
    final tafsirDir = isRtl(widget.info.lang) ? TextDirection.rtl : TextDirection.ltr;
    final trDir = isRtl(s.lang) ? TextDirection.rtl : TextDirection.ltr;
    final hasNotes = v.notes != null;
    final showNotes = notesTab && hasNotes;
    final body = TextStyle(fontSize: s.quranTr, height: 1.7, color: const Color(0xFF2E3B35));

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              '${t('Tafsir')} · ${widget.surah.name} ${localDigits('${widget.surah.n}:$n')}'.toUpperCase(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: qGreen),
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: qTint, borderRadius: BorderRadius.circular(14)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(v.arabic,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontFamily: qFont, fontSize: 22, height: 2.0, color: qInk)),
                      if (v.translation != null) ...[
                        const SizedBox(height: 6),
                        Text.rich(
                          translationSpan(displayTranslation(v.translation!),
                              const TextStyle(fontSize: 14, height: 1.55, color: Color(0xFF2E3B35)),
                              markers: hasNotes),
                          textDirection: trDir,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (hasNotes) ...[
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: false, label: Text(t('Tafsir'))),
                      ButtonSegment(value: true, label: Text(t("Translator's notes"))),
                    ],
                    selected: {showNotes},
                    onSelectionChanged: (x) => setState(() => notesTab = x.first),
                  ),
                  const SizedBox(height: 14),
                ],
                if (showNotes)
                  Text.rich(notesSpan(v.notes!.trim(), body), textDirection: trDir)
                else if (loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (entry == null)
                  Text(t('This verse is explained together with the verses around it.'),
                      style: const TextStyle(fontSize: 14, color: qMuted))
                else ...[
                  Text(entry!.text.trim(), textDirection: tafsirDir, style: body),
                  if (entry!.notes != null) ...[
                    const SizedBox(height: 10),
                    Text(entry!.notes!.trim(),
                        textDirection: tafsirDir,
                        style: body.copyWith(fontSize: s.quranTr - 2, color: qMuted)),
                  ],
                ],
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEDF1EF)))),
            padding: EdgeInsets.fromLTRB(20, 10, 20, 12 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: n > 1 ? () => _go(n - 1) : null,
                      child: Text('‹ ${t('Verse')} ${localDigits('${n - 1 < 1 ? 1 : n - 1}')}'),
                    ),
                    Expanded(
                      child: Text(
                        t('Verse {n} of {total}', {'n': localDigits('$n'), 'total': localDigits('${widget.verses.length}')}),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, color: qMuted),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: n < widget.verses.length ? () => _go(n + 1) : null,
                      child: Text('${t('Verse')} ${localDigits('${n + 1 > widget.verses.length ? n : n + 1}')} ›'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('${widget.info.name} · ${widget.info.publisher} · ${widget.info.version}',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: qFaint)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
