import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/verses.dart';
import '../l10n/l10n.dart';
import 'share_screen.dart';

class FavoritesScreen extends StatelessWidget {
  final AppState state;
  FavoritesScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final lang = state.settings.lang;
    final favs = state.settings.favorites.map(state.verseFor).whereType<Verse>().toList();
    final theme = Theme.of(context);

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(t('Favorites'),
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => _AllVersesPage(state: state),
              )),
              icon: Icon(Icons.add),
              label: Text(t('Add verse')),
            ),
          ],
        ),
        SizedBox(height: 6),
        Text(
          t('Pin a verse to keep it on your lock screen. While pinned, the daily verse is paused.'),
          style: theme.textTheme.bodySmall?.copyWith(color: Color(0xFF55635D)),
        ),
        SizedBox(height: 12),
        if (favs.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Text(t('No favorites yet. Tap the heart on Today, or Add verse.'),
                textAlign: TextAlign.center),
          ),
        for (final v in favs)
          Card(
            margin: EdgeInsets.only(bottom: 10),
            color: Colors.white,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 4, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v.label,
                            style: theme.textTheme.labelMedium?.copyWith(
                                color: Color(0xFF0B6B52), fontWeight: FontWeight.w700)),
                        SizedBox(height: 4),
                        Text(
                          v.translation(lang),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          textDirection: isRtl(lang) ? TextDirection.rtl : TextDirection.ltr,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: state.settings.pinnedRef == v.ref ? t('Unpin') : t('Pin to lock screen'),
                    onPressed: () =>
                        state.settings.pinnedRef == v.ref ? state.unpin() : state.pin(v.ref),
                    icon: Icon(state.settings.pinnedRef == v.ref
                        ? Icons.push_pin
                        : Icons.push_pin_outlined),
                  ),
                  IconButton(
                    tooltip: t('Share verse'),
                    onPressed: () => openShare(context, state, v),
                    icon: Icon(Icons.share_outlined),
                  ),
                  IconButton(
                    tooltip: t('Remove'),
                    onPressed: () => state.removeFavorite(v.ref),
                    icon: Icon(Icons.close),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Every verse in the curated list, so users can favorite any of them.
class _AllVersesPage extends StatefulWidget {
  final AppState state;
  const _AllVersesPage({required this.state});

  @override
  State<_AllVersesPage> createState() => _AllVersesPageState();
}

class _AllVersesPageState extends State<_AllVersesPage> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.settings.lang;
    final q = query.toLowerCase();
    final all = state.library!.verses.where((v) =>
        q.isEmpty ||
        v.ref.contains(q) ||
        v.surah.toLowerCase().contains(q) ||
        v.translation(lang).toLowerCase().contains(q));

    return Scaffold(
      appBar: AppBar(title: Text(t('All verses'))),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) => ListView(
          padding: EdgeInsets.only(bottom: 16 + MediaQuery.paddingOf(context).bottom),
          children: [
            Padding(
              padding: EdgeInsets.all(16),
              child: TextField(
                decoration: InputDecoration(
                  labelText: t('Search by surah, reference or words'),
                  border: OutlineInputBorder(),
                ),
                onChanged: (t) => setState(() => query = t),
              ),
            ),
            for (final v in all)
              ListTile(
                title: Text(v.label),
                subtitle: Text(v.translation(lang), maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  tooltip: state.isFavorite(v.ref) ? t('Remove from favorites') : t('Add to favorites'),
                  onPressed: () => state.toggleFavorite(v.ref),
                  icon: Icon(state.isFavorite(v.ref) ? Icons.favorite : Icons.favorite_border),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
