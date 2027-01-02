import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/l10n.dart';
import '../quran/quran.dart';
import '../quran/widgets.dart';
import 'favorites_screen.dart';
import 'reader_screen.dart';

/// The Quran tab: continue reading, search, all surahs, bookmarks and favorites. No ads here.
class QuranHomeScreen extends StatefulWidget {
  final AppState state;
  const QuranHomeScreen({super.key, required this.state});

  @override
  State<QuranHomeScreen> createState() => _QuranHomeScreenState();
}

class _QuranHomeScreenState extends State<QuranHomeScreen> {
  List<Surah>? _surahs;
  int _list = 0; // 0 surahs, 1 bookmarks, 2 favorites
  final _search = TextEditingController();
  Timer? _debounce;
  List<SearchHit>? _hits;
  bool _searching = false;
  int _searchId = 0;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    Quran.surahs().then((s) {
      if (mounted) setState(() => _surahs = s);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onQuery(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      setState(() {
        _hits = null;
        _searching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final id = ++_searchId;
      setState(() => _searching = true);
      final hits = await Quran.search(q, state.settings.lang);
      if (!mounted || id != _searchId) return;
      setState(() {
        _hits = hits;
        _searching = false;
      });
    });
  }

  (Surah, int)? _parseRef(String ref) {
    final all = _surahs;
    final p = ref.split(':');
    if (all == null || p.length != 2) return null;
    final s = int.tryParse(p[0]), v = int.tryParse(p[1]);
    if (s == null || v == null || s < 1 || s > 114) return null;
    return (all[s - 1], v);
  }

  @override
  Widget build(BuildContext context) {
    final all = _surahs;
    if (all == null) return const Center(child: CircularProgressIndicator());

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('Quran'),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          _continueCard(all),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: _onQuery,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: t('Search surah, verse (67:3) or words'),
              prefixIcon: const Icon(Icons.search, color: qMuted),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: t('Clear'),
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        _onQuery('');
                      },
                    ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE3DF)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE3DF)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_hits == null && !_searching) ...[
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(t('Surahs'))),
                ButtonSegment(value: 1, label: Text(t('Bookmarks'))),
                ButtonSegment(value: 2, label: Text(t('Favorites'))),
              ],
              selected: {_list},
              onSelectionChanged: (v) => setState(() => _list = v.first),
            ),
            const SizedBox(height: 10),
          ],
          Expanded(
            child: _searching
                ? const Center(child: CircularProgressIndicator())
                : _hits != null
                    ? _results(_hits!)
                    : _list == 1
                        ? _bookmarks()
                        : _list == 2
                            ? FavoritesList(state: state)
                            : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 12),
                            itemCount: all.length,
                            itemBuilder: (context, i) => _surahTile(all[i]),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _continueCard(List<Surah> all) {
    final last = _parseRef(state.settings.lastRead ?? '');
    final surah = last?.$1 ?? all.first;
    final verse = last?.$2 ?? 1;
    return Material(
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: qHeaderGradient),
        child: InkWell(
          onTap: () => openReader(context, state, surah, verse: verse),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((last == null ? t('Start reading') : t('Continue reading')).toUpperCase(),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: Color(0xFFE9CF8F))),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text('${surah.name} · ${localDigits('${surah.n}:$verse')}',
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFFF6F1E4))),
                    ),
                    Text(surah.ar,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(fontFamily: qFont, fontSize: 24, height: 2.2, color: Color(0xFFF4E3B8))),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: verse / surah.verses,
                    minHeight: 6,
                    color: const Color(0xFFE9CF8F),
                    backgroundColor: const Color(0x33F6F1E4),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  t('Verse {n} of {total}',
                      {'n': localDigits('$verse'), 'total': localDigits('${surah.verses}')}),
                  style: const TextStyle(fontSize: 12, color: Color(0xFFD5DCD8)),
                ),
                if (state.versesReadToday > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    t('Today: {n} verses read', {'n': localDigits('${state.versesReadToday}')}),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFE9CF8F)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _surahTile(Surah s, {int? verse, String? snippet}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: qLine),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => openReader(context, state, s, verse: verse),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(
                children: [
                  StarBadge(s.n),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          verse == null ? s.name : '${s.name} · ${localDigits('${s.n}:$verse')}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: qInk),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          snippet ?? surahSubtitle(s),
                          maxLines: snippet == null ? 1 : 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, height: 1.4, color: qMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(s.ar,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontFamily: qFont, fontSize: 22, height: 2.0, color: qGreen)),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _results(List<SearchHit> hits) {
    if (hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 32),
        child: Text(t('No results'), textAlign: TextAlign.center, style: const TextStyle(color: qMuted)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: hits.length,
      itemBuilder: (context, i) => _surahTile(hits[i].surah, verse: hits[i].verse, snippet: hits[i].snippet),
    );
  }

  Widget _bookmarks() => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final refs = state.settings.bookmarks;
          if (refs.isEmpty) {
            return Padding(
              padding: const EdgeInsets.only(top: 32),
              child: Text(t('No bookmarks yet. Tap a verse while reading, then Bookmark.'),
                  textAlign: TextAlign.center, style: const TextStyle(color: qMuted)),
            );
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              for (final ref in refs)
                if (_parseRef(ref) case final p?)
                  Dismissible(
                    key: ValueKey('bm-$ref'),
                    direction: DismissDirection.endToStart,
                    onDismissed: (_) => state.toggleBookmark(ref),
                    background: Container(
                      alignment: AlignmentDirectional.centerEnd,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: const Icon(Icons.delete_outline, color: qMuted),
                    ),
                    child: _surahTile(p.$1, verse: p.$2),
                  ),
            ],
          );
        },
      );
}
