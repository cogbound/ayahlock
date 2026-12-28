import 'package:flutter/material.dart';

import '../app_state.dart';
import '../prayer/prayer_calc.dart';
import 'editor_screen.dart';
import 'share_screen.dart';
import '../l10n/l10n.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class TodayScreen extends StatelessWidget {
  final AppState state;
  final VoidCallback? onOpenPrayer;
  TodayScreen({super.key, required this.state, this.onOpenPrayer});

  @override
  Widget build(BuildContext context) {
    final verse = state.verse!;
    final now = DateTime.now();
    final theme = Theme.of(context);
    final fav = state.isFavorite(verse.ref);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${t('Assalamu alaikum')} · ${weekdayName(now.weekday)}, ${localDigits('${now.day}')} ${monthName(now.month)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(color: Color(0xFF55635D)),
                ),
              ),
              // A quiet count of days in a row; it simply restarts after a missed day.
              if (state.settings.streakDays >= 2)
                Container(
                  margin: EdgeInsets.only(left: 8),
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Color(0xFFE3F0EB), borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.nights_stay_outlined, size: 14, color: Color(0xFF0B6B52)),
                      SizedBox(width: 4),
                      Text(t('{n} days in a row', {'n': localDigits('${state.settings.streakDays}')}),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0B6B52))),
                    ],
                  ),
                ),
            ],
          ),
          Text(state.isPinned ? t('Your pinned verse') : t("Today's verse"),
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          SizedBox(height: 10),
          if (state.prayer.hasLocation)
            Builder(builder: (context) {
              final next = nextPrayer(state.prayer, now);
              return OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  alignment: Alignment.centerLeft,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: onOpenPrayer,
                icon: Icon(Icons.access_time, size: 18),
                label: Text(t('Next: {name} at {time}', {'name': t(next.name), 'time': formatTime(next.time)})),
              );
            }),
          SizedBox(height: 10),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1080 / 2340,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: state.preview == null
                      ? ColoredBox(color: Color(0xFF0B2E26))
                      : Image.memory(state.preview!, fit: BoxFit.cover, gaplessPlayback: true),
                ),
              ),
            ),
          ),
          SizedBox(height: 14),
          if (state.isPinned)
            Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: OutlinedButton.icon(
                onPressed: state.unpin,
                icon: Icon(Icons.push_pin_outlined),
                label: Text(t('Unpin and go back to the daily verse')),
              ),
            ),
          Row(
            children: [
              IconButton.outlined(
                tooltip: fav ? t('Remove from favorites') : t('Add to favorites'),
                onPressed: () => state.toggleFavorite(verse.ref),
                icon: Icon(fav ? Icons.favorite : Icons.favorite_border),
              ),
              SizedBox(width: 10),
              IconButton.outlined(
                tooltip: t('Share verse'),
                onPressed: () => openShare(context, state, verse),
                icon: Icon(Icons.share_outlined),
              ),
              SizedBox(width: 10),
              IconButton.outlined(
                tooltip: t('Photo and text position'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => EditorScreen(state: state),
                )),
                icon: Icon(Icons.tune),
              ),
              SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
                  onPressed: state.canSetWallpaper
                      ? () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final error = await state.setNow();
                          messenger.showSnackBar(SnackBar(
                            content: Text(error ?? t('Lock screen updated')),
                          ));
                        }
                      : null,
                  child: Text(t('Set as lock screen')),
                ),
              ),
            ],
          ),
          SizedBox(height: 6),
          Text(
            state.settings.autoDaily && !state.isPinned
                ? t('Changes automatically every day')
                : state.isPinned
                    ? t('Pinned: stays until you unpin')
                    : t('Daily change is off'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: Color(0xFF55635D)),
          ),
        ],
      ),
    );
  }
}
