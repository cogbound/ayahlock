/// Content that is switched off until it has been checked.
///
/// The files stay in the app, so nothing is lost. To show one again,
/// change its `false` to `true`.
library;

/// Tafsir (Al-Mukhtasar). Known problem: 72 English entries carry another
/// verse's number, and 69 of them show that other verse's text.
const tafsirEnabled = false;

/// The translator's footnotes, which are explanations too.
const translatorNotesEnabled = false;

/// Hindi, as an app language and as a translation. Our copy (QuranEnc
/// v1.1.5) has not yet been compared with a second copy.
const hindiEnabled = false;
