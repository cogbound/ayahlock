/// Content that is switched off until it has been checked.
///
/// The files stay in the app, so nothing is lost. To show one again,
/// change its `false` to `true`.
library;

import 'package:flutter/foundation.dart' show kReleaseMode;

/// Tafsir (Al-Mukhtasar). Known problem: 72 English entries carry another
/// verse's number, and 69 of them show that other verse's text.
const tafsirEnabled = false;

/// The translator's footnotes, which are explanations too.
const translatorNotesEnabled = false;

/// Hindi, as an app language and as a translation. Our copy (QuranEnc
/// v1.1.5) has not yet been compared with a second copy.
const hindiEnabled = false;

/// The Islamic stories were written in our own words and a scholar has not
/// read them yet. Until then they show only while testing with `flutter run`,
/// and are left out of the app that is built for the Play Store.
const storiesReviewed = false;
const storiesEnabled = storiesReviewed || !kReleaseMode || bool.fromEnvironment('SHOW_STORIES');
