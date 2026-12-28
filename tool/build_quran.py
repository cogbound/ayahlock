"""Builds assets/quran/ from the verified source files.

Run:  python3 -I tool/build_quran.py <source data dir> <app assets/quran dir>

Rules (see claude/daily-verse-app-status.md in the project):
  * Quran text is never typed or edited by hand. Every string is copied
    byte-for-byte from the source file, and the output is read back and
    compared with the source before the script finishes.
  * Sources: Tanzil Uthmani (Arabic) and QuranEnc translations. Their
    licences forbid changes, so known defects are listed in sources.json
    and the app shows a note plus the English text instead of the defect.

Output:
  surahs.json            surah list (names and verse counts, from Tanzil metadata)
  ar/<n>.json            list of verse strings, exactly as Tanzil
  <lang>/<n>.json        list of verse strings, exactly as QuranEnc
  notes/<lang>/<n>.json  {"verse number": "translator's footnotes"}, exactly as QuranEnc
  sources.json           credits, versions, source checksums and known defects
"""
import hashlib, json, os, sys, unicodedata

src, out = sys.argv[1], sys.argv[2]

TRANSLATIONS = {
    'en': ('quranenc/english_saheeh.json', 'Saheeh International', '1.1.2', 'english_saheeh'),
    'bn': ('quranenc/bengali_zakaria.json', 'Dr. Abu Bakr Muhammad Zakaria', '1.1.1', 'bengali_zakaria'),
    'hi': ('quranenc/hindi_omari.json', 'Maulana Azizul Haque al-Umari', '1.1.5', 'hindi_omari'),
    'ur': ('quranenc/urdu_junagarhi.json', 'Muhammad Ibrahim Junagarhi', '1.1.3', 'urdu_junagarhi'),
}

# Found by tool cross-checks on 2026-10-29. Not edited: the app shows a note
# and the English translation for these verses until the publisher fixes them.
KNOWN_DEFECTS = {
    'bn': {'18:32': 'The source has only a section heading here, not the translation of the verse.'},
    'ur': {'83:18': 'The source has a spelling error in the first word of this verse.'},
}

EXPECTED_SHA = {}
for item in json.load(open(os.path.join(src, 'meta/sources.json'))):
    EXPECTED_SHA[item['path'].removeprefix('data/')] = item['sha256']


def sha(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def load_checked(rel):
    p = os.path.join(src, rel)
    assert sha(p) == EXPECTED_SHA[rel], f'checksum changed: {rel}'
    return json.load(open(p, encoding='utf-8'))


def write(rel, obj):
    p = os.path.join(out, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, 'w', encoding='utf-8') as f:
        json.dump(obj, f, ensure_ascii=False, separators=(',', ':'))


def read(rel):
    return json.load(open(os.path.join(out, rel), encoding='utf-8'))


def by_surah(data):
    """dict 'n' -> list of verse records, checked for order and completeness."""
    res = {}
    for s in range(1, 115):
        vs = data[str(s)]
        assert [v['verse'] for v in vs] == list(range(1, len(vs) + 1)), s
        assert all(v['chapter'] == s for v in vs), s
        res[s] = vs
    assert sum(len(v) for v in res.values()) == 6236
    return res


chapters = load_checked('tanzil/chapters.json')['chapters']
arabic = by_surah(load_checked('tanzil/uthmani.json'))
assert [c['total_verses'] for c in chapters] == [len(arabic[s]) for s in range(1, 115)]

# The Bismillah that starts verse 1 of 112 surahs is shown as a heading in the
# app (as in the printed mushaf), so the app drops the first four words of
# verse 1 for every surah except 1 and 9. Check that those four words really
# are the Bismillah everywhere.
def skeleton(t):
    return ''.join(c for c in unicodedata.normalize('NFD', t) if unicodedata.category(c) != 'Mn')

bism = skeleton(arabic[1][0]['text'])
for s in range(2, 115):
    first4 = ' '.join(arabic[s][0]['text'].split(' ')[:4])
    if s == 9:
        assert skeleton(first4) != bism
    else:
        assert skeleton(first4) == bism, s

write('surahs.json', [
    {'n': c['id'], 'ar': c['name'], 'name': c['transliteration'], 'meaning': c['translation'],
     'type': c['type'], 'verses': c['total_verses']} for c in chapters])

for s, vs in arabic.items():
    write(f'ar/{s}.json', [v['text'] for v in vs])

for lang, (rel, _, _, _) in TRANSLATIONS.items():
    data = by_surah(load_checked(rel))
    for s, vs in data.items():
        assert len(vs) == len(arabic[s])
        write(f'{lang}/{s}.json', [v['text'] for v in vs])
        notes = {str(v['verse']): v['footnotes'] for v in vs if v.get('footnotes')}
        if notes:
            write(f'notes/{lang}/{s}.json', notes)

write('sources.json', {
    'arabic': {'name': 'Tanzil Quran Text (Uthmani)', 'version': '1.1',
               'license': 'Creative Commons Attribution 3.0. Verbatim copies only; changing the text is not allowed.',
               'url': 'https://tanzil.net', 'sha256': EXPECTED_SHA['tanzil/uthmani.json']},
    'translations': {lang: {'translator': who, 'version': ver, 'publisher': 'QuranEnc.com',
                            'url': f'https://quranenc.com/en/browse/{key}',
                            'sha256': EXPECTED_SHA[rel]}
                     for lang, (rel, who, ver, key) in TRANSLATIONS.items()},
    'knownDefects': KNOWN_DEFECTS,
})

# ---- Read everything back and compare with the source, byte for byte ----
assert read('surahs.json')[66]['name'] == chapters[66]['transliteration']
for s, vs in arabic.items():
    assert read(f'ar/{s}.json') == [v['text'] for v in vs], s
for lang, (rel, _, _, _) in TRANSLATIONS.items():
    data = by_surah(json.load(open(os.path.join(src, rel), encoding='utf-8')))
    for s, vs in data.items():
        assert read(f'{lang}/{s}.json') == [v['text'] for v in vs], (lang, s)
        p = os.path.join(out, f'notes/{lang}/{s}.json')
        got = read(f'notes/{lang}/{s}.json') if os.path.exists(p) else {}
        assert got == {str(v['verse']): v['footnotes'] for v in vs if v.get('footnotes')}, (lang, s)

total = sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(out) for f in fs)
print(f'OK: 114 surahs, 6236 verses, Arabic + {len(TRANSLATIONS)} translations verified; {total / 1e6:.1f} MB')
