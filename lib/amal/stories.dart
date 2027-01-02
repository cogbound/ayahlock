import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// A short story in our own simple Bangla, always with its source.
class Story {
  final String id, group, title, sub, source;
  final List<String> text;
  final String? open; // "18:9": the verse where it starts in the Quran
  final String? note; // something the source itself leaves uncertain

  Story.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        group = j['group'] as String,
        title = j['title'] as String,
        sub = j['sub'] as String,
        source = j['source'] as String,
        text = (j['text'] as List).cast<String>(),
        open = j['open'] as String?,
        note = j['note'] as String?;
}

const storyGroups = {
  'prophets': 'Prophets',
  'seerah': "The Prophet's life",
  'sahaba': 'Companions',
  'hadith': 'From hadith',
  'quran': 'From the Quran',
};

List<Story>? _stories;

/// The stories are in Bangla only for now.
Future<List<Story>> loadStories() async {
  final cached = _stories;
  if (cached != null) return cached;
  final j = jsonDecode(await rootBundle.loadString('assets/stories/bn.json')) as Map<String, dynamic>;
  return _stories = [for (final s in j['stories'] as List) Story.fromJson(s as Map<String, dynamic>)];
}
