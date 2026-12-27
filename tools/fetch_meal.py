#!/usr/bin/env python3
"""Türkçe ve İngilizce meali QuranEnc.com'dan alır (Rowwad Tercüme Merkezi, Saheeh International).
QuranEnc şartları: metin değiştirilmez, yayıncı + kaynak + sürüm numarası gösterilir, güncel sürüm kullanılır,
meal gösterilirken uygunsuz reklam bulunmaz (uygulama Kur'an ekranlarında hiç reklam göstermez).
Dipnotlar silinmez; ayetin altına ayrı satırda eklenir. Kullanım: python3 tools/fetch_meal.py"""
import json, os, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
OUT = os.path.join(os.path.dirname(__file__), '..', 'web', 'data', 'quran')
KEYS = {'tr': 'turkish_rwwad', 'en': 'english_saheeh'}
def get(u):
    for i in range(5):
        try:
            return json.loads(urllib.request.urlopen(urllib.request.Request('https://quranenc.com/api/v1/' + u, headers={'User-Agent': 'NamazVakti/1.0 (+https://github.com/hknkaradogan-cpu/Ezanvakti)'}), timeout=60).read())
        except Exception as e:
            err = e; time.sleep(3 * (i + 1))
    raise SystemExit(f'{u}: {err}')
counts = [s['ayahs'] for s in json.load(open(f'{OUT}/surahs.json', encoding='utf-8'))]
info = {t['key']: t for t in get('translations/list')['translations']}
meta = {}
for lang, key in KEYS.items():
    with ThreadPoolExecutor(4) as ex: suras = list(ex.map(lambda n: get(f'translation/sura/{key}/{n}')['result'], range(1, 115)))
    out = []
    for n, rows in enumerate(suras, 1):
        assert [int(r['aya']) for r in rows] == list(range(1, counts[n - 1] + 1)), (key, n)
        out.append([r['translation'].strip() + ('\n' + r['footnotes'].strip() if (r.get('footnotes') or '').strip() else '') for r in rows])
        assert all(out[-1]), (key, n)
    assert sum(map(len, out)) == 6236
    json.dump(out, open(f'{OUT}/{lang}.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    i = info[key]; meta[lang] = {'key': key, 'title': i.get('title'), 'version': str(i.get('version')), 'last_update': i.get('last_update')}
    print(lang, meta[lang], out[112])
json.dump(meta, open(f'{OUT}/meal_kaynak.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
