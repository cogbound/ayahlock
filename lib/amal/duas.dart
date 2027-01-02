import '../data/verses.dart';
import '../quran/quran.dart';

/// Duas that are whole verses of the Quran. Only the short titles and the
/// groups are ours: the text always comes from assets/quran/, never typed here.
class Dua {
  final int surah, verse;
  final String title; // key for t()
  final String group; // key for t()
  const Dua(this.surah, this.verse, this.title, this.group);
  String get ref => '$surah:$verse';
}

const duaGroups = ['Family', 'Forgiveness', 'Hardship', 'Faith'];

const duas = <Dua>[
  Dua(2, 201, 'Good in this world and the next', 'Faith'),
  Dua(17, 24, 'For parents', 'Family'),
  Dua(25, 74, 'For spouse and children', 'Family'),
  Dua(20, 114, 'For more knowledge', 'Faith'),
  Dua(7, 23, 'Asking forgiveness', 'Forgiveness'),
  Dua(21, 87, 'In distress', 'Hardship'),
  Dua(28, 24, 'In time of need', 'Hardship'),
  Dua(14, 40, 'To keep up prayer', 'Faith'),
  Dua(14, 41, 'Forgiveness for parents and believers', 'Family'),
  Dua(23, 118, 'Asking for mercy', 'Forgiveness'),
  Dua(3, 8, 'To stay on the right path', 'Faith'),
  Dua(59, 10, 'For those who believed before us', 'Forgiveness'),
  Dua(2, 286, 'When a burden feels heavy', 'Hardship'),
];

/// The dua's verse, ready to show, share, favorite or pin.
Future<List<(Dua, Verse)>> loadDuas() async => [
      for (final d in duas) (d, await Quran.asVerse(d.surah, d.verse)),
    ];
