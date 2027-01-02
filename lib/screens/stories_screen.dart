import 'package:flutter/material.dart';

import '../amal/stories.dart';
import '../app_state.dart';
import '../l10n/l10n.dart';
import '../quran/quran.dart';
import '../quran/widgets.dart' show qFont;
import '../theme.dart';
import '../widgets/page_parts.dart';
import 'reader_screen.dart';

/// All stories, by kind. Shown only in Bangla (see [storiesEnabled]).
class StoriesScreen extends StatefulWidget {
  final AppState state;
  const StoriesScreen({super.key, required this.state});

  @override
  State<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends State<StoriesScreen> {
  List<Story>? _all;
  int _group = 0; // 0 = all

  @override
  void initState() {
    super.initState();
    loadStories().then((s) {
      if (mounted) setState(() => _all = s);
    });
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final groups = storyGroups.keys.toList();
    return Scaffold(
      appBar: greenBar(t('Islamic stories')),
      body: all == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                ChipRow(
                  labels: [t('All'), for (final g in groups) t(storyGroups[g]!)],
                  selected: _group,
                  onSelected: (i) => setState(() => _group = i),
                ),
                Expanded(
                  child: ListView(
                    key: ValueKey(_group),
                    padding: EdgeInsets.fromLTRB(16, 2, 16, 16 + MediaQuery.paddingOf(context).bottom),
                    children: [
                      for (final s in all)
                        if (_group == 0 || s.group == groups[_group - 1])
                          Padding(padding: const EdgeInsets.only(bottom: 12), child: _card(s)),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _card(Story s) => SoftCard(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => StoryPage(state: widget.state, story: s))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t(storyGroups[s.group]!),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: C.green)),
                  Text(s.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.35)),
                  Text(s.sub, style: const TextStyle(fontSize: 16, height: 1.4, color: Color(0xFF2A3D36))),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: C.muted),
          ],
        ),
      );
}

/// One story, with its source below it.
class StoryPage extends StatelessWidget {
  final AppState state;
  final Story story;
  const StoryPage({super.key, required this.state, required this.story});

  Future<void> _openInQuran(BuildContext context) async {
    final p = story.open!.split(':').map(int.parse).toList();
    final all = await Quran.surahs();
    if (context.mounted) await openReader(context, state, all[p[0] - 1], verse: p[1]);
  }

  Future<void> _next(BuildContext context) async {
    final all = await loadStories();
    final i = all.indexWhere((s) => s.id == story.id);
    if (!context.mounted) return;
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => StoryPage(state: state, story: all[(i + 1) % all.length]),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: greenBar(t(storyGroups[story.group]!)),
        body: ListView(
          padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            Text(story.title, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600, height: 1.3)),
            const SizedBox(height: 12),
            for (final p in story.text)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                // The bundled Quran font draws ﷺ, so it shows on every phone.
                child: Text(p,
                    style: const TextStyle(
                        fontSize: 19, height: 1.65, color: Color(0xFF1F332B), fontFamilyFallback: [qFont])),
              ),
            const SizedBox(height: 6),
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('Where this story comes from'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.green)),
                  const SizedBox(height: 4),
                  Text(story.source, style: const TextStyle(fontSize: 16, height: 1.5, color: Color(0xFF2A3D36))),
                  if (story.note case final n?) ...[
                    const SizedBox(height: 6),
                    Text(n, style: const TextStyle(fontSize: 15, height: 1.45, color: Color(0xFF2A3D36))),
                  ],
                  const SizedBox(height: 6),
                  Text(t('Told in our own simple words; not a word-for-word translation.'),
                      style: const TextStyle(fontSize: 15, height: 1.45, color: C.muted)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (story.open != null) ...[
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                onPressed: () => _openInQuran(context),
                child: Text(t('See in the Quran')),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: () => _next(context),
              child: Text(t('Next story')),
            ),
          ],
        ),
      );
}
