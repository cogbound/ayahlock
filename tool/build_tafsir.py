"""Adds a tafsir (e.g. Al-Mukhtasar from QuranEnc) to assets/quran/tafsir/.

Usage (from the project folder):
  python tool/build_tafsir.py --lang bn --file bengali_mokhtasar.sqlite \
      --name "Al-Mukhtasar fi Tafsir al-Quran" \
      --publisher "Tafsir Center for Quranic Studies / QuranEnc.com" --version 1.0.0

--file can be QuranEnc's SQLite download (unzipped), its CSV download, or a
folder with the API answers 1.json … 114.json (from
https://quranenc.com/api/v1/translation/sura/<key>/<n>). With --list
(the saved https://quranenc.com/api/v1/translations/list) and --key, the
version is read from QuranEnc's own list.

Rules, as for the Quran text: every explanation is copied exactly as published,
never edited; the output is read back and compared with the source before the
script finishes; the source file's checksum and version are recorded.
"""
import argparse, csv, hashlib, json, os, sqlite3, sys

ap = argparse.ArgumentParser()
ap.add_argument('--lang', required=True, choices=['en', 'bn', 'hi', 'ur'])
ap.add_argument('--file', required=True)
ap.add_argument('--name', required=True)
ap.add_argument('--publisher', required=True)
ap.add_argument('--version')
ap.add_argument('--key', help='QuranEnc key, e.g. bengali_mokhtasar')
ap.add_argument('--list', help='saved translations list JSON, to read the version')
args = ap.parse_args()

here = os.path.dirname(os.path.abspath(__file__))
assets = os.path.join(here, '..', 'assets', 'quran')
surahs = json.load(open(os.path.join(assets, 'surahs.json'), encoding='utf-8'))
counts = [s['verses'] for s in surahs]
assert len(counts) == 114 and sum(counts) == 6236


def pick(cols, *names):
    for n in names:
        if n in cols:
            return n
    return None


def read_rows(path):
    """Returns a list of (sura, aya, text, notes)."""
    if os.path.isdir(path):
        rows = []
        for n in range(1, 115):
            j = json.load(open(os.path.join(path, f'{n}.json'), encoding='utf-8-sig'))
            for r in j['result']:
                rows.append((int(r['sura']), int(r['aya']), r['translation'] or '', r.get('footnotes') or None))
        return rows
    if path.lower().endswith('.csv'):
        with open(path, encoding='utf-8-sig', newline='') as f:
            r = csv.DictReader(f)
            cols = [c.strip().lower() for c in r.fieldnames]
            rows = [{k.strip().lower(): v for k, v in row.items()} for row in r]
    else:
        con = sqlite3.connect(path)
        rows, cols = None, None
        for (table,) in con.execute("select name from sqlite_master where type='table'"):
            c = [x[1].lower() for x in con.execute(f'pragma table_info("{table}")')]
            if pick(c, 'sura', 'sura_no', 'surah') and pick(c, 'aya', 'aya_no', 'ayah'):
                cols = c
                cur = con.execute(f'select * from "{table}"')
                names = [d[0].lower() for d in cur.description]
                rows = [dict(zip(names, r)) for r in cur]
                break
        if rows is None:
            sys.exit('No table with sura/aya columns found in ' + path)
    s, a = pick(cols, 'sura', 'sura_no', 'surah'), pick(cols, 'aya', 'aya_no', 'ayah')
    t = pick(cols, 'translation', 'text', 'tafsir')
    n = pick(cols, 'footnotes', 'notes')
    if not t:
        sys.exit(f'No text column found; columns are {cols}')
    return [(int(r[s]), int(r[a]), r[t] or '', (r[n] or None) if n else None) for r in rows]


src = os.path.abspath(args.file)
if os.path.isdir(src):
    h = hashlib.sha256()
    for n in range(1, 115):
        h.update(open(os.path.join(src, f'{n}.json'), 'rb').read())
    sha = h.hexdigest()
else:
    sha = hashlib.sha256(open(src, 'rb').read()).hexdigest()

version = args.version
if args.list and args.key:
    lst = json.load(open(args.list, encoding='utf-8-sig'))
    items = lst.get('translations', lst) if isinstance(lst, dict) else lst
    for it in items:
        if it.get('key') == args.key:
            version = str(it.get('version'))
if not version:
    sys.exit('Version unknown: pass --version, or --list and --key')
rows = read_rows(src)

# Structure checks: every verse exactly once, in range.
data = [[None] * c for c in counts]
for sura, aya, text, notes in rows:
    assert 1 <= sura <= 114 and 1 <= aya <= counts[sura - 1], (sura, aya)
    assert data[sura - 1][aya - 1] is None, f'duplicate {sura}:{aya}'
    data[sura - 1][aya - 1] = [text, notes]
missing = [f'{i + 1}:{j + 1}' for i, s in enumerate(data) for j, v in enumerate(s) if v is None]
assert not missing, f'{len(missing)} verses missing, e.g. {missing[:5]}'
empty = sum(1 for s in data for v in s if not (v[0] or '').strip())

out_dir = os.path.join(assets, 'tafsir')
os.makedirs(out_dir, exist_ok=True)
out = os.path.join(out_dir, f'{args.lang}.json')
with open(out, 'w', encoding='utf-8') as f:
    json.dump(data, f, ensure_ascii=False, separators=(',', ':'))

# Read back and compare with the source rows, byte for byte.
back = json.load(open(out, encoding='utf-8'))
for sura, aya, text, notes in rows:
    assert back[sura - 1][aya - 1] == [text, notes], (sura, aya)

idx_path = os.path.join(out_dir, 'index.json')
idx = json.load(open(idx_path, encoding='utf-8')) if os.path.exists(idx_path) else {}
idx[args.lang] = {'name': args.name, 'publisher': args.publisher, 'version': version, 'key': args.key,
                  'sourceFile': os.path.basename(src), 'sha256': sha}
json.dump(idx, open(idx_path, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)

print(f'OK: {args.lang} tafsir, 6236 verses verified ({empty} without separate text), '
      f'{os.path.getsize(out) / 1e6:.1f} MB, source sha256 {sha[:12]}…')
