import 'package:flutter/material.dart';

import '../amal/duas.dart';
import '../app_state.dart';
import '../data/verses.dart';
import '../l10n/l10n.dart';
import '../quran/quran.dart';
import '../quran/widgets.dart';
import '../theme.dart';
import '../widgets/page_parts.dart';
import 'reader_screen.dart';
import 'share_screen.dart';

/// Duas from the Quran, by need. Every text is a whole verse from the app's Quran.
class DuaScreen extends StatefulWidget {
  final AppState state;
  const DuaScreen({super.key, required this.state});

  @override
  State<DuaScreen> createState() => _DuaScreenState();
}

class _DuaScreenState extends State<DuaScreen> {
  List<(Dua, Verse)>? _all;
  int _group = 0; // 0 = all

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    loadDuas().then((d) {
      if (mounted) setState(() => _all = d);
    });
  }

  Future<void> _pin(Verse v) async {
    final messenger = ScaffoldMessenger.of(context);
    final on = state.settings.pinnedRef == v.ref;
    on ? await state.unpin() : await state.pinVerse(v);
    if (!on) messenger.showSnackBar(SnackBar(content: Text(t('Pinned: stays until you unpin'))));
  }

  Future<void> _openInQuran(Dua d) async {
    final all = await Quran.surahs();
    if (mounted) await openReader(context, state, all[d.surah - 1], verse: d.verse);
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return Scaffold(
      appBar: greenBar(t('Duas from the Quran')),
      body: all == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                ChipRow(
                  labels: [t('All'), for (final g in duaGroups) t(g)],
                  selected: _group,
                  onSelected: (i) => setState(() => _group = i),
                ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: state,
                    builder: (context, _) => ListView(
                      key: ValueKey(_group), // each group starts at its top
                      padding: EdgeInsets.fromLTRB(16, 2, 16, 16 + MediaQuery.paddingOf(context).bottom),
                      children: [
                        for (final (d, v) in all)
                          if (_group == 0 || d.group == duaGroups[_group - 1])
                            Padding(padding: const EdgeInsets.only(bottom: 12), child: _card(d, v)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _card(Dua d, Verse v) {
    final lang = state.settings.lang;
    final fav = state.isFavorite(v.ref);
    final pinned = state.settings.pinnedRef == v.ref;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t(d.title),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.3, color: C.green)),
          Text(v.label, style: const TextStyle(fontSize: 14, height: 1.4, color: C.muted)),
          const SizedBox(height: 4),
          Text(v.arabic,
              textDirection: TextDirection.rtl,
              style: const TextStyle(fontFamily: qFont, fontSize: 26, height: 1.95, wordSpacing: 0, color: C.ink)),
          const SizedBox(height: 6),
          Text(v.translation(lang),
              textDirection: isRtl(lang) ? TextDirection.rtl : TextDirection.ltr,
              style: const TextStyle(fontSize: 16, height: 1.5, color: Color(0xFF2A3D36))),
          Row(
            children: [
              IconButton(
                tooltip: fav ? t('Remove from favorites') : t('Add to favorites'),
                onPressed: () => state.toggleFavoriteVerse(v),
                icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? C.rose : C.muted),
              ),
              IconButton(
                tooltip: pinned ? t('Unpin') : t('Pin to lock screen'),
                onPressed: () => _pin(v),
                icon: Icon(pinned ? Icons.push_pin : Icons.push_pin_outlined, color: pinned ? C.green : C.muted),
              ),
              IconButton(
                tooltip: t('Share'),
                onPressed: () => openShare(context, state, v),
                icon: const Icon(Icons.share_outlined, color: C.muted),
              ),
              const Spacer(),
              TextButton(onPressed: () => _openInQuran(d), child: Text(t('See in the Quran'))),
            ],
          ),
        ],
      ),
    );
  }
}
